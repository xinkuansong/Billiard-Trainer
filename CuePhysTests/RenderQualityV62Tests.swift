import XCTest
import ImageIO
import SwiftUI
import SceneKit
import Metal
import MetalKit
@testable import CuePhys

/// Deterministic visual experiments, not a phone performance benchmark.
@MainActor
final class RenderQualityV62Tests: XCTestCase {
    /// Scene-only assets for a Figma proposal, not an implemented P01 page.
    func testP01C56ProposalSceneAssets() throws {
        let dir = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("output/table-page-adaptation/P01/c56-r01/scene-assets")
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        let s=AngleTrainingScene();s.configureDailyClearanceRendering();s.setupScene(mobileRendering:true)
        s.hideAllBalls()
        let y=s.surfaceY+BallPhysics.radius, cue=SCNVector3(-0.35,y,0.22), target=SCNVector3(0.55,y,-0.18)
        s.showBall(key:PositionPlayBall.cueKey,scenePosition:cue);s.showBall(key:"_8",scenePosition:target)
        let rig=try XCTUnwrap(s.cameraRig)
        let renderer=SCNRenderer(device:try XCTUnwrap(MTLCreateSystemDefaultDevice()),options:nil)
        renderer.scene=s;renderer.pointOfView=s.cameraNode;renderer.delegate=s.contactOcclusion
        renderer.autoenablesDefaultLighting=false
        for mode in ["2d","3d"] {
            let size=mode=="2d" ? CGSize(width:1221,height:676) : CGSize(width:1748,height:804)
            rig.viewportSize=size
            if mode=="2d" {
                s.setCameraMode(.topDown2D,animated:false);rig.fitLandscapeTable(viewSize:size);rig.applyTopDown2D()
                s.background.contents=UIColor.clear
            } else {
                s.setCameraMode(.perspective3D,animated:false)
                rig.usesTwoViewCameraControls=true;rig.usesSimpleCueCamera=true;rig.usesMergedCamera=true;rig.usesSurfaceCamera=true
                XCTAssertTrue(rig.enterPlayerView(.thirdPerson,cue:cue,aim:SCNVector3(target.x-cue.x,0,target.z-cue.z),duration:0))
                for _ in 0..<240 { rig.update(deltaTime:1/120) }
            }
            for _ in 0..<3 { _=renderer.snapshot(atTime:0,with:size,antialiasingMode:.multisampling4X) }
            let shot=renderer.snapshot(atTime:0,with:size,antialiasingMode:.multisampling4X)
            try XCTUnwrap(shot.pngData()).write(to:dir.appendingPathComponent(mode+".png"))
            XCTAssertEqual(s.visibleBalls().count,2)
        }
    }

    func testP01TemporaryOverlayReleasesAndKeepsMainScene() async throws {
        let window = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow))
        let s = AngleTrainingScene();s.configureDailyClearanceRendering();s.setupScene(mobileRendering:true)
        let rig = try XCTUnwrap(s.cameraRig)
        rig.usesTwoViewCameraControls=true;rig.usesSimpleCueCamera=true;rig.usesMergedCamera=true;rig.usesSurfaceCamera=true
        rig.viewportSize=CGSize(width:874,height:402)
        let cue=SCNVector3(0,s.surfaceY+BallPhysics.radius,0),aim=SCNVector3(-1,0,0)
        XCTAssertTrue(rig.enterPlayerView(.thirdPerson,cue:cue,aim:aim,duration:0))
        let view=SCNView(frame:CGRect(x:0,y:0,width:874,height:402));view.scene=s;view.pointOfView=s.cameraNode
        let coordinator=AngleSceneView.Coordinator(scene:s,cameraMode:.perspective3D,interactionMode:.cameraControl)
        coordinator.scnView=view;window.addSubview(view)
        defer { AngleSceneView.dismantleUIView(view,coordinator:coordinator);view.removeFromSuperview() }
        let sourceCue = try XCTUnwrap(s.cueBallNode)
        for _ in 0..<6 {
            weak var releasedView:SCNView?
            weak var releasedScene:SCNScene?
            try autoreleasepool {
                let pose=s.cameraNode.simdTransform
                XCTAssertTrue(rig.beginTemporaryTopDown(aim:aim))
                coordinator.updateTemporaryTopDownOverlay()
                let overlay=try XCTUnwrap(view.subviews.compactMap { $0 as? SCNView }.first)
                releasedView=overlay;releasedScene=overlay.scene
                XCTAssertFalse(overlay.scene === s)
                XCTAssertTrue(view.scene === s)
                let copiedCue=try XCTUnwrap(overlay.scene?.rootNode.childNode(withName:sourceCue.name ?? "",recursively:true))
                sourceCue.position.x += 0.01
                SCNTransaction.flush()
                let presentedX = sourceCue.presentation.position.x
                coordinator.updateTemporaryTopDownOverlay()
                XCTAssertEqual(copiedCue.position.x,presentedX,accuracy:0.0001)
                XCTAssertEqual(s.cameraNode.simdTransform,pose)
                rig.endTemporaryTopDown();coordinator.updateTemporaryTopDownOverlay()
                XCTAssertTrue(view.subviews.compactMap { $0 as? SCNView }.isEmpty)
            }
            try await Task.sleep(for:.milliseconds(150))
            XCTAssertNil(releasedView);XCTAssertNil(releasedScene)
        }
    }

    func testP01HostTeardownAndReentryOwnSeparateScenes() async throws {
        let window=try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow))
        for daily in [false,true,false,true] {
            weak var releasedScene:AngleTrainingScene?
            weak var releasedCoordinator:AngleSceneView.Coordinator?
            autoreleasepool {
                let s=AngleTrainingScene();if daily { s.configureDailyClearanceRendering() };s.setupScene(mobileRendering:true)
                releasedScene=s
                let view=SCNView(frame:window.bounds);view.scene=s;view.pointOfView=s.cameraNode
                let coordinator=AngleSceneView.Coordinator(scene:s,cameraMode:.perspective3D,interactionMode:.cameraControl)
                releasedCoordinator=coordinator;coordinator.scnView=view;view.delegate=coordinator.frameDelegate
                coordinator.frameDelegate.contact=s.contactOcclusion
                window.addSubview(view);coordinator.startRenderLoop()
                XCTAssertTrue(coordinator.scene === view.scene)
                AngleSceneView.dismantleUIView(view,coordinator:coordinator)
                XCTAssertNil(view.scene);XCTAssertNil(view.pointOfView);XCTAssertFalse(view.isPlaying)
                view.removeFromSuperview()
            }
            try await Task.sleep(for:.milliseconds(200))
            XCTAssertNil(releasedCoordinator);XCTAssertNil(releasedScene)
        }
    }

    func testDailyShadowAndPerspectiveComparison() throws {
        try dailyPerfGate()
        let size = CGSize(width: 1400, height: 800)
        let board = BreakSimulator.breakShot(rack: RackLayout.make(.chineseEightBall, seed: 52), power: 8)
        XCTAssertTrue(board.settled)
        for (name, profile, lens) in [("current", MobileReferenceLighting.SpecializedProfile.combined, false),
                                      ("reference-shadow", .reflection, false), ("narrower", .reflection, true)] {
            let s = AngleTrainingScene()
            s.renderingProfile = profile; s.usesClothLightingPrototype = true
            s.sceneExposureOffset = -0.1; s.usesDailyPerspective = lens
            s.setupScene(mobileRendering: true)
            s.hideAllBalls()
            for (key, point) in board.board.onTable {
                s.showBall(key: key, scenePosition: PositionPlayShotSolver.scenePoint(point, surfaceY: s.surfaceY))
            }
            let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
            renderer.scene = s; renderer.pointOfView = s.cameraNode; renderer.delegate = s.contactOcclusion
            renderer.autoenablesDefaultLighting = false
            let rig = try XCTUnwrap(s.cameraRig)
            rig.viewportSize = size
            s.setCameraMode(.perspective3D, animated: false)
            for pose in ["overview", "aim"] {
                if pose == "overview" { XCTAssertTrue(rig.observeWholeTable(yaw: .pi / 2)) }
                else {
                    rig.enterAiming(cueBallPosition: SCNVector3(0, s.surfaceY + AngleSceneCalculator.ballRadius, 0.4),
                                    targetDirection: SCNVector3(0, 0, -1), entryZoom: 0.25)
                }
                for _ in 0..<180 { rig.update(deltaTime: 1/60) }
                for _ in 0..<5 { _ = renderer.snapshot(atTime: 1, with: size, antialiasingMode: .multisampling4X) }
                let shot = renderer.snapshot(atTime: 1, with: size, antialiasingMode: .multisampling4X)
                try XCTUnwrap(shot.pngData()).write(to: dailyPerfDirectory.appendingPathComponent("visual-repair-\(pose)-\(name).png"))
            }
        }
    }

    func testDailyExposureVisualComparison() throws {
        try dailyPerfGate()
        let size = CGSize(width: 1200, height: 600)
        let board = BreakSimulator.breakShot(rack: RackLayout.make(.chineseEightBall, seed: 52), power: 8)
        XCTAssertTrue(board.settled)
        for (name, exposure) in [("reference", CGFloat(-0.45)), ("brighter", CGFloat(-0.1))] {
            let s = AngleTrainingScene()
            s.renderingProfile = .combined
            s.usesClothLightingPrototype = true
            s.sceneExposureOffset = exposure
            s.setupScene(mobileRendering: true)
            try requireClothPrototype(s)
            s.hideAllBalls()
            for (key, point) in board.board.onTable {
                s.showBall(key: key, scenePosition: PositionPlayShotSolver.scenePoint(point, surfaceY: s.surfaceY))
            }
            let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
            renderer.scene = s; renderer.pointOfView = s.cameraNode
            renderer.delegate = s.contactOcclusion
            renderer.autoenablesDefaultLighting = false
            s.cameraRig?.viewportSize = size
            for (pose, mode) in [("2d", AngleTrainingScene.CameraMode.topDown2D), ("3d", .perspective3D)] {
                s.setCameraMode(mode, animated: false)
                s.cameraRig?.fitLandscapeTable(viewSize: size)
                if mode == .perspective3D {
                    XCTAssertTrue(s.cameraRig?.observeWholeTable(yaw: .pi / 2) == true)
                    for _ in 0..<180 { s.cameraRig?.update(deltaTime: 1/60) }
                } else { s.cameraRig?.applyTopDown2D() }
                for _ in 0..<5 { _ = renderer.snapshot(atTime: 1, with: size, antialiasingMode: .multisampling4X) }
                let shot = renderer.snapshot(atTime: 1, with: size, antialiasingMode: .multisampling4X)
                try XCTUnwrap(shot.pngData()).write(to: dailyPerfDirectory.appendingPathComponent("exposure-\(pose)-\(name).png"))
            }
        }
    }

    func testDailyRenderingProfilesAreSceneLocal() throws {
        let reference = AngleTrainingScene()
        reference.renderingProfile = .reference
        reference.setupScene(mobileRendering: true)
        func verify(_ scene: AngleTrainingScene, _ profile: MobileReferenceLighting.SpecializedProfile) {
            var ballCount = 0, clothCount = 0
            scene.rootNode.enumerateHierarchy { node, _ in
                for material in node.geometry?.materials ?? [] {
                    guard let source = material.shaderModifiers?[.surface] else { continue }
                    if source.contains("roomReflection") {
                        ballCount += 1
                        XCTAssertEqual(source.contains("// v2SplitSum"), profile.usesReflection)
                        XCTAssertEqual(source.contains("for(int i=0;i<64;++i)"), !profile.usesReflection)
                    }
                    if material.name == "TaiNi" {
                        clothCount += 1
                        XCTAssertEqual(source.contains("// v2AnalyticShadow"), profile.usesShadow)
                        XCTAssertEqual(source.contains("int samplesX=shadowPossible?"), !profile.usesShadow)
                    }
                }
            }
            XCTAssertGreaterThan(ballCount, 0); XCTAssertGreaterThan(clothCount, 0)
        }
        let daily = AngleTrainingScene()
        daily.configureDailyClearanceRendering()
        daily.setupScene(mobileRendering: true)
        verify(daily, .reflection)
        XCTAssertEqual(daily.cameraNode.camera?.exposureOffset ?? 0, -0.1, accuracy: 0.0001)
        XCTAssertFalse(daily.usesClothLightingPrototype)
        XCTAssertNil(reference.sceneExposureOffset)
        XCTAssertFalse(reference.usesDailyPerspective)
        verify(reference, .reference)
        for profile in [MobileReferenceLighting.SpecializedProfile.shadow, .reflection, .combined] {
            let candidate = AngleTrainingScene()
            candidate.renderingProfile = profile
            candidate.setupScene(mobileRendering: true)
            verify(candidate, profile); verify(reference, .reference)
            candidate.enhanceBallMaterials()
            for room in RoomStyle.allCases {
                candidate.installReferenceRoom(style: room)
                verify(candidate, profile); verify(reference, .reference)
            }
        }
    }

    /// Measures resume latency separately from steady rendering; does not claim device power savings.
    func testDailyIdleResumeLatency() async throws {
        let window = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows).first(where: \.isKeyWindow))
        var rows: [[String: Any]] = []
        for mode in [AngleTrainingScene.CameraMode.topDown2DRotated, .perspective3D] {
            let s = try scene(mobile: true)
            s.setCameraMode(mode, animated: false)
            let view = SCNView(frame: window.bounds)
            view.scene = s; view.pointOfView = s.cameraNode
            view.antialiasingMode = .multisampling4X
            let coordinator = AngleSceneView.Coordinator(scene: s, cameraMode: mode, interactionMode: .cameraControl)
            coordinator.scnView = view; coordinator.contentIsAnimating = false
            coordinator.installFPSReadout(in: view)
            view.delegate = coordinator.frameDelegate
            coordinator.frameDelegate.contact = s.contactOcclusion
            let clock = ResumeFrameClock()
            s.contactOcclusion?.didRenderFrame = { clock.record() }
            window.addSubview(view)
            coordinator.startRenderLoop(); coordinator.requestInteractiveFrames()
            defer {
                s.contactOcclusion?.didRenderFrame = nil
                AngleSceneView.dismantleUIView(view, coordinator: coordinator)
                view.removeFromSuperview()
            }
            let ball = try XCTUnwrap(s.cueBallNode)
            for trial in 0..<3 {
                try await Task.sleep(for: .seconds(2))
                XCTAssertTrue(coordinator.isDisplayLinkPaused)
                clock.reset()
                let start = CACurrentMediaTime()
                coordinator.requestInteractiveFrames()
                let wakeEnd = CACurrentMediaTime()
                ball.position.x += 0.001
                for _ in 0..<30 {
                    coordinator.requestInteractiveFrames()
                    ball.position.x += 0.001
                    try await Task.sleep(for: .milliseconds(16))
                }
                let stamps = clock.snapshot()
                XCTAssertGreaterThan(stamps.count, 2)
                let intervals = zip(stamps.dropFirst(), stamps).map { ($0 - $1) * 1000 }
                rows.append(["mode": mode == .perspective3D ? "3d" : "2d", "trial": trial,
                    "wakeSynchronousMS": (wakeEnd - start) * 1000,
                    "firstRenderCallbackMS": ((stamps.first ?? start) - start) * 1000,
                    "intervalsMS": intervals, "device": UIDevice.current.model])
            }
        }
        let data = try JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys])
        print("DAILY_IDLE_RESUME " + String(decoding: data, as: UTF8.self))
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        attachment.name = "daily-idle-resume"; attachment.lifetime = .keepAlways; add(attachment)
    }

    func testDailyAimResumeLatency() async throws {
        try await measureDailyAimResumeLatency(profile: .reference)
    }

    func testDailyCombinedAimResumeLatency() async throws {
        try await measureDailyAimResumeLatency(profile: .combined)
    }

    private func measureDailyAimResumeLatency(profile: MobileReferenceLighting.SpecializedProfile, clothPrototype: Bool = false) async throws {
        #if !targetEnvironment(simulator)
        try XCTSkipUnless(ProcessInfo.processInfo.thermalState == .nominal, "Aim-resume audit requires nominal start")
        #endif
        let window = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows).first(where: \.isKeyWindow))
        let board = BreakSimulator.breakShot(rack: RackLayout.make(.chineseEightBall, seed: 52), power: 8)
        XCTAssertTrue(board.settled)
        var rows: [[String: Any]] = []
        for mode in [AngleTrainingScene.CameraMode.topDown2DRotated, .perspective3D] {
            let vm = PositionPlayViewModel()
            vm.scene.renderingProfile = profile
            vm.scene.usesClothLightingPrototype = clothPrototype
            vm.setupScene(mobileRendering: true)
            if clothPrototype { try requireClothPrototype(vm.scene) }
            vm.cameraMode = mode; vm.scene.setCameraMode(mode, animated: false)
            vm.aimMode = .free; vm.loadBoard(board.board)
            let target = try XCTUnwrap(board.board.onTable.keys.sorted().first { $0 != PositionPlayBall.cueKey })
            vm.handleTableTap(world: try XCTUnwrap(vm.scene.allBallNodes[target]).position)
            let ready = CACurrentMediaTime() + 10
            while vm.isComputing && CACurrentMediaTime() < ready { try await Task.sleep(for: .milliseconds(20)) }
            XCTAssertFalse(vm.isComputing)
            let view = SCNView(frame: window.bounds)
            view.scene = vm.scene; view.pointOfView = vm.scene.cameraNode; view.antialiasingMode = .multisampling4X
            let coordinator = AngleSceneView.Coordinator(scene: vm.scene, cameraMode: mode, interactionMode: .cameraControl)
            coordinator.scnView = view; coordinator.contentIsAnimating = false
            coordinator.draggableBallNodes = vm.draggableCueOnly
            coordinator.installFPSReadout(in: view)
            coordinator.frameDelegate.contact = vm.scene.contactOcclusion; view.delegate = coordinator.frameDelegate
            let clock = ResumeFrameClock()
            vm.scene.contactOcclusion?.didRenderFrame = { clock.record() }
            window.addSubview(view); coordinator.startRenderLoop(); coordinator.requestInteractiveFrames()
            defer {
                vm.scene.contactOcclusion?.didRenderFrame = nil
                AngleSceneView.dismantleUIView(view, coordinator: coordinator); view.removeFromSuperview()
            }
            for explicitWake in [false, true, false, true] {
                try await Task.sleep(for: .seconds(3))
                guard ProcessInfo.processInfo.thermalState.rawValue < 2 else {
                    XCTFail("Stop aim-resume diagnostic at severe thermal state"); return
                }
                XCTAssertTrue(coordinator.isDisplayLinkPaused)
                let hitStart = CACurrentMediaTime()
                _ = coordinator.hitTestBall(at: CGPoint(x: view.bounds.midX, y: view.bounds.midY))
                let hitMS = (CACurrentMediaTime() - hitStart) * 1000
                clock.reset()
                let start = CACurrentMediaTime()
                if explicitWake { coordinator.updateContentActivity(true, cameraMode: mode) }
                vm.setAimWheelDragging(true)
                vm.nudgeFreeAim(byDegrees: 0.04)
                let inputMS = (CACurrentMediaTime() - start) * 1000
                for _ in 0..<30 {
                    try await Task.sleep(for: .milliseconds(16))
                    vm.nudgeFreeAim(byDegrees: 0.04)
                }
                let stamps = clock.snapshot()
                vm.setAimWheelDragging(false)
                coordinator.updateContentActivity(false, cameraMode: mode)
                XCTAssertGreaterThan(stamps.count, 2)
                rows.append(["mode": mode == .perspective3D ? "3d" : "2d", "profile": profile.rawValue, "clothPrototype": clothPrototype, "explicitWake": explicitWake,
                    "hitTestMS": hitMS, "firstInputMS": inputMS, "thermal": ProcessInfo.processInfo.thermalState.rawValue,
                    "firstRenderCallbackMS": ((stamps.first ?? start) - start) * 1000,
                    "intervalsMS": zip(stamps.dropFirst(), stamps).map { ($0 - $1) * 1000 }])
            }
        }
        let data = try JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys])
        print("DAILY_AIM_RESUME " + String(decoding: data, as: UTF8.self))
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        attachment.name = "daily-aim-resume"; attachment.lifetime = .keepAlways; add(attachment)
    }

    func testFixedCameraChangedPixelFootprint() throws {
        let width = 600, height = 1000
        func pixels(_ image: UIImage) throws -> [UInt8] {
            let cg = try XCTUnwrap(image.cgImage)
            var bytes = [UInt8](repeating: 0, count: width * height * 4)
            let context = try XCTUnwrap(CGContext(data: &bytes, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
            return bytes
        }
        func delta(_ a: [UInt8], _ b: [UInt8]) -> [String: Double] {
            var count = 0, tiles = Set<Int>()
            var minX = width, minY = height, maxX = -1, maxY = -1
            for y in 0..<height { for x in 0..<width {
                let i = (y * width + x) * 4
                if a[i] != b[i] || a[i+1] != b[i+1] || a[i+2] != b[i+2] || a[i+3] != b[i+3] {
                    count += 1; tiles.insert((y / 32) * ((width + 31) / 32) + x / 32)
                    minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
                }
            } }
            return ["changedPixels": Double(count), "changedFraction": Double(count)/Double(width*height),
                    "boundingRectangleFraction": count == 0 ? 0 : Double((maxX-minX+1)*(maxY-minY+1))/Double(width*height),
                    "changedTiles32": Double(tiles.count)]
        }
        var report: [[String: Any]] = []
        for mode in [AngleTrainingScene.CameraMode.topDown2DRotated, .perspective3D] {
            let s = try scene(mobile: true)
            s.hideAllBalls()
            let board = BreakSimulator.breakShot(rack: RackLayout.make(.chineseEightBall, seed: 52), power: 8)
            XCTAssertTrue(board.settled)
            for (key, point) in board.board.onTable {
                s.showBall(key: key, scenePosition: PositionPlayShotSolver.scenePoint(point, surfaceY: s.surfaceY))
            }
            s.setCameraMode(mode, animated: false)
            s.cameraRig?.fitRotatedTable(viewSize: CGSize(width: width, height: height))
            if mode == .topDown2DRotated { s.cameraRig?.applyTopDown2DRotated() }
            let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
            renderer.scene = s; renderer.pointOfView = s.cameraNode; renderer.delegate = s.contactOcclusion
            func frame() throws -> [UInt8] {
                SCNTransaction.flush()
                return try pixels(renderer.snapshot(atTime: 0, with: CGSize(width: width, height: height), antialiasingMode: .multisampling4X))
            }
            _ = try frame()
            let before = try frame()
            let stable = delta(before, try frame())
            XCTAssertEqual(stable["changedPixels"], 0, "Static reference must be deterministic before interpreting damage")
            let ball = try XCTUnwrap(s.cueBallNode)
            ball.position.x += 0.02
            let moved = try frame()
            let changes = delta(before, moved)
            XCTAssertGreaterThan(changes["changedPixels"] ?? 0, 0)
            report.append(["mode": mode == .perspective3D ? "3d" : "2d", "width": width, "height": height,
                           "singleBallStepMeters": 0.02, "stable": stable, "movement": changes])
        }
        let data = try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
        print("FIXED_CAMERA_PIXEL_FOOTPRINT " + String(decoding: data, as: UTF8.self))
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        attachment.name = "fixed-camera-pixel-footprint"; attachment.lifetime = .keepAlways; add(attachment)
    }

    func testEventDrivenIdleCandidateWakesForSceneAction() async throws {
        let s = try scene(mobile: true)
        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        view.scene = s; view.pointOfView = s.cameraNode
        let window = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow))
        window.addSubview(view)
        let coordinator = AngleSceneView.Coordinator(scene: s, cameraMode: .perspective3D, interactionMode: .cameraControl)
        coordinator.scnView = view; coordinator.contentIsAnimating = false
        view.delegate = coordinator.frameDelegate
        coordinator.frameDelegate.contact = s.contactOcclusion
        coordinator.eventDrivenIdle = true
        coordinator.startRenderLoop(); coordinator.requestInteractiveFrames()
        defer { AngleSceneView.dismantleUIView(view, coordinator: coordinator); view.removeFromSuperview() }
        try await Task.sleep(for: .seconds(2))
        XCTAssertTrue(coordinator.isDisplayLinkPaused)
        let callbacks = coordinator.displayLinkCallbackCount
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(coordinator.displayLinkCallbackCount, callbacks, "Idle must stop callbacks, not merely return early")
        let node = try XCTUnwrap(s.cueBallNode)
        let start = node.position.x
        node.runAction(.moveBy(x: 0.1, y: 0, z: 0, duration: 0.6), completionHandler: nil)
        // Deliberately no coordinator/SwiftUI wake: prove SceneKit invalidation.
        try await Task.sleep(for: .seconds(1.5))
        XCTAssertEqual(node.position.x, start + 0.1, accuracy: 0.001)
        XCTAssertGreaterThan(coordinator.displayLinkCallbackCount, callbacks)
        XCTAssertTrue(coordinator.isDisplayLinkPaused)
        view.frame.size = CGSize(width: 400, height: 500)
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(s.cameraRig?.viewportSize, view.bounds.size, "Layout invalidation must wake a sleeping coordinator")
        XCTAssertTrue(coordinator.isDisplayLinkPaused)
        let invisible = SCNNode(); s.rootNode.addChildNode(invisible)
        invisible.runAction(.moveBy(x: 0.2, y: 0, z: 0, duration: 0.4), completionHandler: nil)
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(invisible.position.x, 0.2, accuracy: 0.001, "Actions without geometry must also complete")
        XCTAssertTrue(coordinator.isDisplayLinkPaused)
        coordinator.updateContentActivity(true, cameraMode: .perspective3D)
        XCTAssertFalse(coordinator.isDisplayLinkPaused)
        XCTAssertTrue(view.isPlaying)
        coordinator.stopRenderLoop()
        coordinator.eventDrivenIdle = false
        coordinator.contentIsAnimating = false
        coordinator.startRenderLoop(); coordinator.requestInteractiveFrames()
        try await Task.sleep(for: .seconds(1.5))
        let oldStart = coordinator.displayLinkCallbackCount
        let oldTime = CACurrentMediaTime()
        try await Task.sleep(for: .seconds(1))
        let oldCount = coordinator.displayLinkCallbackCount - oldStart
        XCTAssertGreaterThan(oldCount, 0, "Reference polling must actually run for the comparison")
        print("IDLE_CALLBACK_COMPARISON old=\(oldCount) oldSeconds=\(CACurrentMediaTime()-oldTime) new=0 measuredSeconds=1")
    }

    func testContactPackingUpdatesOnceAndSkipsUnchangedFrames() throws {
        for batched in [false, true] {
            let s = try scene(mobile: true)
            let material = ContactWriteCountingMaterial()
            material.name = "TaiNi"
            let plane = SCNPlane(width: 0.1, height: 0.1)
            plane.materials = [material]
            let hidden = SCNNode(geometry: plane); hidden.isHidden = true
            try XCTUnwrap(s.tableNode).addChildNode(hidden)
            let contact = MobileContactOcclusion(scene: s, batchesUniforms: batched)
            let groups = (s.allBallNodes.count + 3) / 4
            XCTAssertEqual(material.writes, batched ? 1 : groups)
            let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
            renderer.scene = s; renderer.pointOfView = s.cameraNode; renderer.delegate = contact
            func frame(_ time: Double) {
                SCNTransaction.flush()
                _ = renderer.snapshot(atTime: time, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
            }
            frame(0); frame(0.01)
            let settledWrites = material.writes
            frame(0.02)
            XCTAssertEqual(material.writes, settledWrites, "Static frames must not republish contact data")
            let balls = s.allBallNodes.sorted { $0.key < $1.key }.map(\.value)
            for index in stride(from: 0, to: balls.count, by: 4) { balls[index].position.x += 0.02 }
            frame(0.03)
            XCTAssertEqual(material.writes - settledWrites, batched ? 1 : groups,
                           "Moving one ball in every group must produce one packed update")
            let afterMove = material.writes
            frame(0.04)
            XCTAssertEqual(material.writes, afterMove)
        }
    }

    func testCanopyMovingBallFrames() throws {
        try compareCanopyMovingFrames()
    }

    func testCachedBlockerMovingFrames() throws {
        try compareCanopyMovingFrames(cachesBlockerGeometry: true)
    }

    func testCombinedCachedShaderMovingFrames() throws {
        try compareCanopyMovingFrames(cachesBlockerGeometry: true, cachesReflectionSamples: true)
    }

    private func compareCanopyMovingFrames(cachesBlockerGeometry: Bool = false, cachesReflectionSamples: Bool = false, specialized: Bool = false, clothPrototype: Bool = false) throws {
        let s = try scene(mobile: true, profile: clothPrototype ? .combined : nil, clothPrototype: clothPrototype)
        if cachesBlockerGeometry { try applyCachedBlockerGeometry(to: s) }
        if cachesReflectionSamples { try applyCachedReflectionSamples(to: s) }
        if specialized && !clothPrototype { try applySpecializedReflection(to: s); try applySpecializedShadow(to: s) }
        if clothPrototype { try requireClothPrototype(s) }
        XCTAssertTrue(s.applyClothColor(.tournamentBlue))
        let y = s.surfaceY + AngleSceneCalculator.ballRadius
        s.applyBallLayout(cueBallPosition: SCNVector3(0, y, 0), targetBallNumber: 8,
                          targetPosition: SCNVector3(1.22, y, -0.4))
        s.cameraNode.position = SCNVector3(1.34, 2.5, 0.75)
        s.cameraNode.look(at: SCNVector3(1.22, s.surfaceY, 0))
        s.cameraNode.camera?.usesOrthographicProjection = true
        s.cameraNode.camera?.orthographicScale = 0.70
        let ball = try XCTUnwrap(s.allBallNodes["_8"])
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = s; renderer.pointOfView = s.cameraNode; renderer.delegate = s.contactOcclusion
        let size = CGSize(width: 600, height: 600)
        SCNTransaction.flush()
        _ = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
        // Exercise the presentation-node path used by production SCNActions.
        ball.runAction(.move(to: SCNVector3(1.22, y, 0.4), duration: 0.1))
        var cloth: SCNMaterial?
        s.tableNode?.enumerateChildNodes { node, _ in
            if let m = node.geometry?.materials.first(where: { $0.name == "TaiNi" }) { cloth = m }
        }
        let ballIndex = try XCTUnwrap(s.allBallNodes.keys.sorted().firstIndex(of: "_8"))
        var frames = Set<Data>()
        var lastImage: UIImage?
        for frame in 0...12 {
            // 8 m/s at 120 Hz, parallel to the short rail, no physics changes.
            SCNTransaction.flush()
            let image = renderer.snapshot(atTime: 1 + Double(frame)/120, with: size, antialiasingMode: .multisampling4X)
            let data = try XCTUnwrap(cloth?.value(forKey: "contactUniforms") as? NSData)
            var group = matrix_identity_float4x4
            data.getBytes(&group, range: NSRange(location: (ballIndex / 4) * 64, length: 64))
            let center = group[ballIndex % 4]
            XCTAssertEqual(center.x, ball.presentation.worldPosition.x, accuracy: 0.0001)
            XCTAssertEqual(center.y, ball.presentation.worldPosition.z, accuracy: 0.0001)
            frames.insert(try XCTUnwrap(image.pngData()))
            lastImage = image
            if [0, 6, 12].contains(frame) {
                let attachment = XCTAttachment(image: image)
                attachment.name = "canopy-moving-\(frame)"; attachment.lifetime = .keepAlways; add(attachment)
                if ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil {
                    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                    try image.pngData()!.write(to: directory.appendingPathComponent("moving-\(frame).png"))
                }
            }
        }
        XCTAssertEqual(frames.count, 13, "Moving ball/contact bindings must produce distinct frames")
        let settled = renderer.snapshot(atTime: 1.1, with: size, antialiasingMode: .multisampling4X)
        func pixels(_ image: UIImage) throws -> [UInt8] {
            let cg = try XCTUnwrap(image.cgImage)
            var bytes = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
            let context = try XCTUnwrap(CGContext(data: &bytes, width: cg.width, height: cg.height,
                bitsPerComponent: 8, bytesPerRow: cg.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
            return bytes
        }
        let movingPixels = try pixels(XCTUnwrap(lastImage))
        let settledPixels = try pixels(settled)
        let maxDifference = zip(movingPixels, settledPixels).map { abs(Int($0)-Int($1)) }.max() ?? 0
        XCTAssertLessThanOrEqual(maxDifference, 3, "Same pose/time must not move a lagging shadow on the next render")
        if ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil {
            try XCTUnwrap(settled.pngData()).write(to: directory.appendingPathComponent("moving-settled.png"))
        }
    }

    func testEmitterAboveTableOverview() throws {
        let s = try scene(mobile: true)
        let rig = MobileReferenceLighting.rig
        XCTAssertTrue(s.applyClothColor(.tournamentBlue))
        s.rootNode.childNode(withName: "reference_room", recursively: false)?.isHidden = true
        s.background.contents = UIColor(white: 0.10, alpha: 1)
        let outline = SCNMaterial()
        outline.lightingModel = .constant
        outline.diffuse.contents = UIColor(red: 1, green: 0.84, blue: 0.4, alpha: 1)
        for emitter in rig.panels {
            let face = SCNPlane(width: 2*simd_length(emitter.u), height: 2*simd_length(emitter.v))
            let translucent = outline.copy() as! SCNMaterial
            translucent.transparency = 0.07 * emitter.gain
            translucent.isDoubleSided = true
            translucent.writesToDepthBuffer = false
            face.materials = [translucent]
            let panel = SCNNode(geometry: face)
            panel.transform = emitter.transform
            panel.castsShadow = false
            s.rootNode.addChildNode(panel)
            let corners = emitter.corners
            let vertices = corners.map { SCNVector3($0.x, $0.y, $0.z) }
            let indices: [Int32] = [0,1,1,2,2,3,3,0]
            let geometry = SCNGeometry(sources: [SCNGeometrySource(vertices: vertices)],
                elements: [SCNGeometryElement(indices: indices, primitiveType: .line)])
            geometry.materials = [outline]
            let border = SCNNode(geometry: geometry); border.castsShadow = false
            s.rootNode.addChildNode(border)
        }
        s.cameraNode.position = SCNVector3(3.4, 6.8, 4.6)
        s.cameraNode.look(at: SCNVector3(0, 1.75, 0))
        s.cameraNode.camera?.usesOrthographicProjection = true
        s.cameraNode.camera?.orthographicScale = 3.0
        XCTAssertGreaterThan(s.cameraNode.position.y, Float(rig.panelHeight))
        SCNTransaction.flush()
        try capture(s, name: "above-light-overview", size: CGSize(width: 1800, height: 1800))
    }

    func testTableSizedEmitterEvidence() throws {
        let s = try scene(mobile: true)
        let panels = s.rootNode.childNodes.filter { $0.name == "S267AreaPanel" }
        XCTAssertEqual(panels.count, 2)
        let rig = MobileReferenceLighting.rig
        XCTAssertEqual(rig.panelWidth, 2 * Double(TablePhysics.innerLength))
        XCTAssertEqual(rig.panelDepth + 2 * rig.panelOffset, 2 * Double(TablePhysics.innerWidth))
        XCTAssertEqual(rig.panelDepth, 2 * rig.panelOffset)
        for (node, emitter) in zip(panels, rig.panels) {
            let light = try XCTUnwrap(node.light)
            XCTAssertEqual(light.areaExtents.x, Float(2*simd_length(emitter.u)))
            XCTAssertEqual(light.areaExtents.y, Float(2*simd_length(emitter.v)))
            XCTAssertLessThan(emitter.normal.y, 0)
            let direction = node.simdConvertVector(SIMD3<Float>(0, 0, -1), to: nil)
            XCTAssertLessThan(simd_length(direction - SIMD3<Float>(emitter.normal)), 1e-6)
            XCTAssertEqual(simd_dot(emitter.u, emitter.v), 0, accuracy: 1e-9)
            let actual = node.simdWorldPosition
            XCTAssertLessThan(simd_length(actual - SIMD3<Float>(emitter.center)), 1e-6)
        }
        let positions: [(String, Float, Float)] = [("centre", 0, 0), ("short-rail", 1.22, 0), ("long-rail", 0, 0.585)]
        for (name, x, z) in positions {
            let y = s.surfaceY + AngleSceneCalculator.ballRadius
            s.applyBallLayout(cueBallPosition: SCNVector3(x - 0.18, y, z - 0.12),
                              targetBallNumber: 8, targetPosition: SCNVector3(x, y, z))
            s.setCueBallHomeOrientation(simd_quatf(angle: 0, axis: SIMD3<Float>(0, 1, 0)))
            s.cameraNode.position = SCNVector3(x + 0.12, 2.1, z + 0.7)
            s.cameraNode.look(at: SCNVector3(x, s.surfaceY, z))
            s.cameraNode.camera?.usesOrthographicProjection = true
            s.cameraNode.camera?.orthographicScale = 0.30
            XCTAssertTrue(s.applyClothColor(.tournamentBlue))
            SCNTransaction.flush()
            try capture(s, name: "table-sized-" + name, size: CGSize(width: 900, height: 900))
        }
    }

    private var directory: URL {
        if let path = ProcessInfo.processInfo.environment["V62_SHOT_DIR"] {
            if path == "device" { return FileManager.default.temporaryDirectory.appendingPathComponent("render-quality-v62") }
            return URL(fileURLWithPath: path)
        }
        #if targetEnvironment(simulator)
        return URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("output/render-quality-v62")
        #else
        return FileManager.default.temporaryDirectory.appendingPathComponent("render-quality-v62")
        #endif
    }

    private func scene(mobile: Bool = false, profile: MobileReferenceLighting.SpecializedProfile? = nil, clothPrototype: Bool = false) throws -> AngleTrainingScene {
        let scene = AngleTrainingScene()
        if let profile { scene.renderingProfile = profile }
        scene.usesClothLightingPrototype = clothPrototype
        scene.setupScene(mobileRendering: mobile)
        let y = scene.surfaceY + AngleSceneCalculator.ballRadius
        scene.applyBallLayout(cueBallPosition: SCNVector3(-0.45,y,0), targetBallNumber: 3,
                              targetPosition: SCNVector3(0.35,y,0.12))
        scene.setCueBallHomeOrientation(simd_quatf(angle: 0, axis: SIMD3<Float>(0,1,0)))
        scene.setCameraMode(.perspective3D, animated: false)
        let rig = try XCTUnwrap(scene.cameraRig)
        rig.enterAiming(cueBallPosition: SCNVector3(-0.45,y,0), targetDirection: SCNVector3(0.8,0,0.12))
        for _ in 0..<120 { rig.update(deltaTime: 1/60) }
        return scene
    }

    private func materials(_ scene: AngleTrainingScene, body: (SCNMaterial) -> Void) {
        for node in scene.allBallNodes.values {
            node.enumerateChildNodes { n,_ in n.geometry?.materials.forEach(body) }
            node.geometry?.materials.forEach(body)
        }
    }

    private func capture(_ scene: AngleTrainingScene, name: String, antialiasing: SCNAntialiasingMode = .multisampling4X, size: CGSize = CGSize(width: 1176, height: 2000)) throws {
        guard ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil else { return }
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = scene; renderer.pointOfView = scene.cameraNode
        renderer.delegate = scene.contactOcclusion
        renderer.autoenablesDefaultLighting = false
        _ = renderer.snapshot(atTime: 0, with: size, antialiasingMode: antialiasing)
        let shot = renderer.snapshot(atTime: 0, with: size, antialiasingMode: antialiasing)
        let dest = directory.appendingPathComponent(name + ".png")
        try FileManager.default.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
        try XCTUnwrap(shot.pngData()).write(to: dest)
        let a = XCTAttachment(image: shot); a.name=name; a.lifetime = .keepAlways;add(a)
    }

    func testContactGeometryAudit() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let s = try scene(mobile: true)
        var rows: [[String: Any]] = []
        s.rootNode.enumerateChildNodes { node, _ in
            guard let geometry = node.geometry,
                  let source = geometry.sources(for: .vertex).first,
                  source.usesFloatComponents, source.bytesPerComponent == 4 else { return }
            let names = geometry.materials.compactMap(\.name)
            guard names.contains("TaiNi") || names.contains(where: { $0.hasPrefix("Lime__") }) ||
                    node.parent?.parent?.parent?.name == "cueBall" ||
                    node.parent?.parent?.name == "cueBall" else { return }
            var low = SIMD3<Float>(repeating: .greatestFiniteMagnitude)
            var high = SIMD3<Float>(repeating: -.greatestFiniteMagnitude)
            var heights: [String: Int] = [:]
            let sourceIndex = geometry.sources.firstIndex(where: { $0.semantic == .vertex }) ?? 0
            let vertexChannel = geometry.geometrySourceChannels?[sourceIndex].intValue ?? 0
            var indices = Set(0..<source.vectorCount)
            if names.contains("TaiNi") {
                indices.removeAll()
                for (index, element) in geometry.elements.enumerated() where names[index % names.count] == "TaiNi" {
                    do {
                        let faces = try PocketLeatherMesh.decode(element)
                        var flatFaces: [[[Float]]] = []
                        for face in faces {
                            let points: [SCNVector3] = stride(from: vertexChannel, to: face.count, by: element.indicesChannelCount).map { offset in
                                let i = Int(face[offset])
                                return source.data.withUnsafeBytes { bytes in
                                    let start = source.dataOffset + i * source.dataStride
                                    return node.convertPosition(SCNVector3(bytes.loadUnaligned(fromByteOffset:start,as:Float.self),
                                        bytes.loadUnaligned(fromByteOffset:start+4,as:Float.self),
                                        bytes.loadUnaligned(fromByteOffset:start+8,as:Float.self)), to:s.rootNode)
                                }
                            }
                            let ys = points.map(\.y)
                            if let lowY=ys.min(), let highY=ys.max(), highY-lowY < 0.00001, highY > 0.79, highY < 0.801 {
                                flatFaces.append(points.map { [$0.x,$0.y,$0.z] })
                            }
                        }
                        rows.append(["flatClothFaces":flatFaces,"vertexChannel":vertexChannel])
                        for face in faces {
                            for offset in stride(from: vertexChannel, to: face.count, by: element.indicesChannelCount) {
                                indices.insert(Int(face[offset]))
                            }
                        }
                    } catch { XCTFail("Cannot decode cloth mesh: \(error)") }

                }
            }
            source.data.withUnsafeBytes { bytes in
                for i in indices {
                    let start = source.dataOffset + i * source.dataStride
                    let v = SCNVector3(bytes.loadUnaligned(fromByteOffset: start, as: Float.self),
                                       bytes.loadUnaligned(fromByteOffset: start+4, as: Float.self),
                                       bytes.loadUnaligned(fromByteOffset: start+8, as: Float.self))
                    let w = node.convertPosition(v, to: s.rootNode)
                    low = simd_min(low, SIMD3(w.x,w.y,w.z)); high = simd_max(high, SIMD3(w.x,w.y,w.z))
                    heights[String(format: "%.5f",w.y), default: 0] += 1
                }
            }
            rows.append(["node":node.name ?? "", "materials":names,
                         "min":[low.x,low.y,low.z],"max":[high.x,high.y,high.z], "yHistogram":heights])
        }
        s.rootNode.enumerateChildNodes { node, _ in
            guard let light = node.light, light.castsShadow else { return }
            rows.append(["shadowMode":light.shadowMode.rawValue,"orthographicScale":light.orthographicScale,
                         "zNear":light.zNear,"zFar":light.zFar,"autoProjection":light.automaticallyAdjustsShadowProjection,
                         "bias":light.shadowBias,"surfaceY":s.surfaceY])
        }
        for point in [SIMD2<Float>(0,0), SIMD2<Float>(0.8,0.3), SIMD2<Float>(-0.8,-0.3)] {
            let hits = s.rootNode.hitTestWithSegment(from: SCNVector3(point.x,1.2,point.y),
                                                     to: SCNVector3(point.x,0.5,point.y),
                                                     options: [SCNHitTestOption.searchMode.rawValue:SCNHitTestSearchMode.all.rawValue,
                                                               SCNHitTestOption.backFaceCulling.rawValue:false, SCNHitTestOption.ignoreHiddenNodes.rawValue:true])
            rows.append(["probe":[point.x,point.y],"hits":hits.map { hit -> [String:Any] in
                let m = hit.node.geometry?.materials ?? []
                return ["y":hit.worldCoordinates.y, "material":m.isEmpty ? "" : m[hit.geometryIndex % m.count].name ?? ""]
            }])
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject:rows,options:[.prettyPrinted,.sortedKeys])
            .write(to:directory.appendingPathComponent("geometry-audit.json"))
        XCTAssertFalse(rows.isEmpty)
    }

    /// A pipeline compilation failure can leave transforms and UI tests green.
    /// This fixed fixture must actually render a substantial green cloth region.
    func testCandidateClothRenders() throws {
        let s = try scene(mobile: true)
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = s; renderer.pointOfView = s.cameraNode
        renderer.delegate = s.contactOcclusion
        renderer.autoenablesDefaultLighting = false
        let size = CGSize(width: 294, height: 500)
        _ = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
        let shot = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
        let cg = try XCTUnwrap(shot.cgImage)
        var pixels = [UInt8](repeating: 0, count: 294 * 500 * 4)
        let greenPixels = try pixels.withUnsafeMutableBytes { bytes -> Int in
            let context = try XCTUnwrap(CGContext(data: bytes.baseAddress, width: 294, height: 500,
                bitsPerComponent: 8, bytesPerRow: 294 * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(cg, in: CGRect(origin: .zero, size: size))
            var green = 0
            for i in stride(from: 0, to: bytes.count, by: 4) {
                let r = Int(bytes[i]), g = Int(bytes[i+1]), b = Int(bytes[i+2])
                if g > 25 && g * 10 > r * 13 && g * 10 > b * 11 { green += 1 }
            }
            return green
        }
        XCTAssertGreaterThan(Double(greenPixels) / Double(294 * 500), 0.30,
            "Candidate cloth did not render; inspect SceneKit pipeline compilation logs")
    }

    func testCandidateIsolationCameraAndAsset() throws {
        XCTAssertNotNil(MobileTableRendering.environmentURL)
        XCTAssertNotNil(MobileTableRendering.railOcclusion)
        let baseline = try scene()
        let candidate = try scene(mobile: true)
        let later = try scene()
        func hasPocketShader(_ scene: AngleTrainingScene) -> Bool {
            var found = false
            scene.tableNode?.enumerateChildNodes { node, _ in
                for material in node.geometry?.materials ?? [] {
                    if material.shaderModifiers?[.surface]?.contains("pocketVolume") == true { found = true }
                }
            }
            return found
        }
        XCTAssertFalse(hasPocketShader(baseline))
        XCTAssertTrue(hasPocketShader(candidate))
        XCTAssertFalse(hasPocketShader(later))
        func hasInlayShader(_ scene: AngleTrainingScene) -> Bool {
            var found = false
            scene.tableNode?.enumerateChildNodes { node, _ in
                found = found || (node.geometry?.materials.contains { $0.shaderModifiers?[.surface]?.contains("inlayY") == true } ?? false)
            }
            return found
        }
        XCTAssertFalse(hasInlayShader(baseline))
        XCTAssertTrue(hasInlayShader(candidate))
        XCTAssertFalse(hasInlayShader(later))
        XCTAssertTrue(MobilePocketOcclusion.isAvailable)
        XCTAssertTrue(candidate.mobileRendering)
        XCTAssertNotNil(candidate.contactOcclusion)
        XCTAssertNil(baseline.contactOcclusion)
        XCTAssertNil(later.contactOcclusion)
        XCTAssertFalse(later.mobileRendering)
        XCTAssertNil(later.lightingEnvironment.contents)
        XCTAssertTrue(SCNMatrix4EqualToMatrix4(baseline.cameraNode.transform,candidate.cameraNode.transform))
        XCTAssertEqual(baseline.cameraNode.camera?.fieldOfView,candidate.cameraNode.camera?.fieldOfView)
        XCTAssertEqual(baseline.cameraNode.camera?.exposureOffset,candidate.cameraNode.camera?.exposureOffset)
        XCTAssertEqual(baseline.background.contents as? UIColor,candidate.background.contents as? UIColor)
        for key in baseline.allBallNodes.keys {
            let a = try XCTUnwrap(baseline.allBallNodes[key])
            let b = try XCTUnwrap(candidate.allBallNodes[key])
            XCTAssertTrue(SCNMatrix4EqualToMatrix4(a.transform,b.transform),key)
            if let m=a.geometry?.firstMaterial,let n=b.geometry?.firstMaterial { XCTAssertFalse(m === n) }
        }
        try capture(baseline,name:"candidate/baseline")
        try capture(candidate,name:"candidate/mobile")
        let markers=candidate.addPocketMarkers().compactMap { $0 as? PocketLeatherMarker }
        XCTAssertEqual(markers.count,6)
        candidate.setPocketHighlight(markers[3],style:.selected)
        XCTAssertEqual(markers.filter { $0.style == .target }.map(\.pocketIndex),[3])
        candidate.clearPocketHighlights()
        XCTAssertTrue(markers.allSatisfy { $0.style == .original })
    }

    func testBedContactVisualAblation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        // Measurement from S6-flatfaces/bed-proof.json, five independent points.
        // Diagnostic only: no production mesh, ball position or physics change.
        let measuredBedY: Float = 0.7947376370429993
        for variant in 0..<3 {
            let s = try scene(mobile: true)
            if variant >= 1 {
                let worldLift = s.surfaceY - measuredBedY
                s.tableNode?.enumerateChildNodes { node, _ in
                    let lift = node.convertVector(SCNVector3(0, worldLift, 0), from: s.rootNode)
                    for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                        material.shaderModifiers = [.geometry:"""
                        #pragma body
                        float4 bedWorld = scn_node.modelTransform * _geometry.position;
                        if (abs(bedWorld.y - \(measuredBedY)) < 0.00001) {
                            _geometry.position.xyz += float3(\(lift.x), \(lift.y), \(lift.z));
                        }
                        """]
                    }
                }
            }
            if variant == 2 {
                s.rootNode.enumerateChildNodes { node, _ in
                    guard let light = node.light, light.castsShadow else { return }
                    light.shadowMapSize = CGSize(width: 2048, height: 2048)
                }
            }
            try capture(s, name: "bed/B\(variant)")
        }
    }

    func testLightTransportAblation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for variant in 0..<3 {
            let s = try scene(mobile: true)
            let y=s.surfaceY+AngleSceneCalculator.ballRadius
            for (i,number) in [1,3,6,8,9,14].enumerated() {
                let ball=try XCTUnwrap(s.allBallNodes["_\(number)"])
                ball.isHidden=false
                ball.position=SCNVector3(Float(i/3)*0.4+0.15,y,Float(i%3)*0.22-0.22)
            }
            s.cameraRig?.handleObservationPinch(scale:0.5)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime:1/60) }
            if variant >= 1 {
                s.rootNode.enumerateChildNodes { node, _ in
                    for m in node.geometry?.materials ?? [] { m.ambientOcclusion.contents = 1.0 }
                }
            }
            if variant == 2 {
                s.rootNode.enumerateChildNodes { node, _ in
                    if node.light?.type == .ambient { node.light?.intensity = 0 }
                }
            }
            try capture(s, name:"transport/T\(variant)")
        }
    }

    func testHemisphereLighting() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        guard ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil else {
            throw XCTSkip("Explicit visual experiment; generate S9-bounce/bounce.hdr before selecting this test")
        }
        let source = URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("output/render-quality-v62/S9-bounce/bounce.hdr")
        XCTAssertTrue(FileManager.default.fileExists(atPath:source.path))
        for (variant,ambient) in [CGFloat(0),30,120].enumerated() {
            let s = try scene(mobile:true)
            s.lightingEnvironment.contents = source
            s.rootNode.enumerateChildNodes { n,_ in
                if n.light?.type == .ambient { n.light?.intensity = ambient }
            }
            let y=s.surfaceY+AngleSceneCalculator.ballRadius
            for (i,number) in [1,3,6,8,9,14].enumerated() {
                let ball=try XCTUnwrap(s.allBallNodes["_\(number)"])
                ball.isHidden=false
                ball.position=SCNVector3(Float(i/3)*0.4+0.15,y,Float(i%3)*0.22-0.22)
            }
            // Same normal observation pose as S8.
            s.cameraRig?.handleObservationPinch(scale:0.5)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime:1/60) }
            try capture(s,name:"bounce/H\(variant)")
        }
    }

    func testShadowProjectionCoverage() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for variant in 0..<3 {
            let s = try scene(mobile:true)
            if variant >= 1 {
                s.rootNode.enumerateChildNodes { node, _ in
                    guard let light = node.light, light.castsShadow else { return }
                    // The measured table fits a 1.61m sphere about the bed center.
                    // Preserve direction; give a fixed 4m-wide shadow projection.
                    node.simdPosition = SIMD3<Float>(0,s.surfaceY,0) - node.simdWorldFront * 3
                    light.automaticallyAdjustsShadowProjection = false
                    light.orthographicScale = 2
                    light.zNear = 0.5
                    light.zFar = 6
                    light.shadowMapSize = CGSize(width:variant == 1 ? 1024 : 2048,
                                                 height:variant == 1 ? 1024 : 2048)
                }
            }
            try capture(s,name:"projection/P\(variant)")
        }
    }

    func testWoodGrainContrast() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (variant,weight) in [Float(1),0.5,0.25].enumerated() {
            let s = try scene(mobile:true)
            if variant > 0 {
                s.tableNode?.enumerateChildNodes { n,_ in
                    for material in n.geometry?.materials ?? [] where ["Wood","BlackWood"].contains(material.name ?? "") {
                        var modifiers = material.shaderModifiers ?? [:]
                        modifiers[.surface] = """
                        #pragma body
                        _surface.diffuse.rgb = mix(float3(0.045,0.023,0.012), _surface.diffuse.rgb, \(weight));
                        """
                        material.shaderModifiers = modifiers
                    }
                }
            }
            try capture(s,name:"wood/W\(variant)")
        }
    }

    func testWoodVarnish() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for variant in 0..<3 {
            let s = try scene(mobile:true)
            s.tableNode?.enumerateChildNodes { n,_ in
                for m in n.geometry?.materials ?? [] where ["Wood","BlackWood"].contains(m.name ?? "") {
                    m.roughness.contents = variant == 2 ? Float(0.35) : Float(0.24)
                    if variant >= 1 {
                        m.shaderModifiers = [.surface:"""
                        #pragma body
                        _surface.diffuse.rgb = mix(float3(0.045,0.023,0.012), _surface.diffuse.rgb, 0.5);
                        """]
                    }
                }
            }
            try capture(s,name:"varnish/V\(variant)")
        }
    }

    /// Exercise the real analytical replay and SCNAction lifecycle at 60 time samples/s.
    /// Encoded image sequences are visual evidence only, not measured presentation fps.
    func testOffsetKeyPlaybackComparison() throws {
        try realPlaybackVisualSequence(contactPrototype: false, baselineLighting: true, outputPrefix: "baseline/")
        try realPlaybackVisualSequence(contactPrototype: false, outputPrefix: "offset/")
    }

    func testSixPocketCloseupReplay() throws {
        for index in 0..<6 {
            try realPlaybackVisualSequence(contactPrototype: false, outputPrefix: "pocket\(index)/", highResolution: true, modes: ["pocket"], pocketIndex: index, pocketCloseup: true)
        }
    }

    func testSixPocketVisualReplay() throws {
        for index in 0..<6 {
            try realPlaybackVisualSequence(contactPrototype: false, outputPrefix: "pocket\(index)/", highResolution: true, modes: ["pocket"], pocketIndex: index)
        }
    }

    func testPocketDepthVisibilityAudit() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit depth visibility diagnostic")
        for level in 0...2 {
            let s = try scene(mobile: true)
            for node in s.allBallNodes.values { node.isHidden = true }
            let pockets = AngleSceneCalculator.pocketPositions(surfaceY: s.surfaceY)
            XCTAssertEqual(pockets.count, 6)
            for (index, pocket) in pockets.enumerated() {
                let node = try XCTUnwrap(s.allBallNodes[index == 0 ? "cueBall" : "_\(index)"])
                node.isHidden = false
                node.position = SCNVector3(pocket.x, s.surfaceY + AngleSceneCalculator.ballRadius - Float(level) * 2 * AngleSceneCalculator.ballRadius, pocket.z)
            }
            s.cameraRig?.handleObservationPinch(scale: 0.3)
            for view in ["front", "orbit"] {
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "depth\(level)-\(view)")
            }
            s.setCameraMode(.topDown2DRotated, animated: false)
            s.cameraNode.camera?.orthographicScale = 3.5
            try capture(s, name: "depth\(level)-top")
        }
    }

    func testPocketDropVisualCandidate() throws {
        try realPlaybackVisualSequence(contactPrototype: false, highResolution: true, modes: ["pocket"])
    }

    func testCurrentFullResolutionPlayback() throws {
        try realPlaybackVisualSequence(contactPrototype: false, highResolution: true)
    }

    func testRealPlaybackVisualSequence() throws {
        try realPlaybackVisualSequence(contactPrototype: false)
    }

    func testContactPlaybackVisualSequence() throws {
        try realPlaybackVisualSequence(contactPrototype: true)
    }

    func testBallOcclusionRealPlayback() throws {
        try realPlaybackVisualSequence(contactPrototype: false, ballOcclusion: true)
    }

    private func realPlaybackVisualSequence(contactPrototype: Bool, ballOcclusion: Bool = false, baselineLighting: Bool = false, outputPrefix: String = "", highResolution: Bool = false, modes: [String] = ["slow", "fast-multiball", "pocket"], pocketIndex: Int? = nil, pocketCloseup: Bool = false) throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        guard ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil else {
            throw XCTSkip("Explicit evidence directory required for motion runner")
        }
        for mode in modes {
            let s = try scene(mobile: true)
            if baselineLighting {
                s.lightingEnvironment.intensity = 0.7
                s.rootNode.enumerateChildNodes { node, _ in
                    if node.light?.castsShadow == true {
                        node.light?.intensity = 8
                        node.position = SCNVector3(0, s.surfaceY + 2.2, 0)
                        node.eulerAngles = SCNVector3(-Float.pi / 2, 0, 0)
                    }
                }
            }
            if contactPrototype {
                s.lightingEnvironment.contents = directory.appendingPathComponent("broad-bounce.hdr")
                s.lightingEnvironment.intensity = 0.7
                s.rootNode.enumerateChildNodes { node, _ in
                    if node.light?.castsShadow == true { node.light?.intensity = 8 }
                    for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                        material.diffuse.contents = UIColor(red: 0.11, green: 0.40, blue: 0.29, alpha: 1)
                    }
                }
            }
            let y = s.surfaceY + AngleSceneCalculator.ballRadius
            for node in s.allBallNodes.values { node.isHidden = true }
            let cue = try XCTUnwrap(s.cueBallNode)
            cue.isHidden = false
            cue.position = SCNVector3(-0.45, y, 0)
            var balls: [ObstacleBall] = []
            if mode == "fast-multiball" {
                for number in 1...15 {
                    let row = (number - 1) / 5, column = (number - 1) % 5
                    let position = SCNVector3(0.05 + Float(row)*0.22, y, Float(column-2)*0.18)
                    let node = try XCTUnwrap(s.allBallNodes["_\(number)"])
                    node.isHidden = false; node.position = position
                    balls.append(ObstacleBall(name: "_\(number)", position: position))
                }
            }
            let pocket = AngleSceneCalculator.pocketPositions(surfaceY: s.surfaceY)[pocketIndex ?? 5]
            if mode == "pocket" {
                cue.position = SCNVector3(0,y,0.3)
                if pocketIndex != nil {
                    if let index = pocketIndex, index < 4 {
                        cue.position = SCNVector3(pocket.x - (pocket.x > 0 ? 0.3 : -0.3), y,
                                                 pocket.z - (pocket.z > 0 ? 0.3 : -0.3))
                    } else {
                        cue.position = SCNVector3(0, y, pocket.z > 0 ? 0.3 : -0.3)
                    }
                }
            }
            if mode != "slow" {
                s.cameraRig?.handleObservationPinch(scale: 0.5)
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            }
            if pocketCloseup {
                // Diagnostic camera only: world X/Z plane, Y up, meters.
                let inward = -simd_normalize(SIMD2<Float>(pocket.x, pocket.z))
                s.cameraNode.camera?.usesOrthographicProjection = false
                s.cameraNode.camera?.fieldOfView = 45
                s.cameraNode.position = SCNVector3(pocket.x + inward.x * 0.65, s.surfaceY + 0.6, pocket.z + inward.y * 0.65)
                s.cameraNode.look(at: SCNVector3(pocket.x, s.surfaceY, pocket.z))
                SCNTransaction.flush()
            }
            let aim = mode == "pocket"
                ? SCNVector3(pocket.x-cue.position.x, 0, pocket.z-cue.position.z)
                : SCNVector3(1,0,0)
            let prediction = ShotPredictor.simulateFree(cueBall: cue.position, aimDir: aim,
                velocity: mode == "slow" ? 0.18 : (mode == "pocket" ? 1.1 : 3),
                spinX: mode == "slow" ? 0.45 : 0, spinY: 0, surfaceY: s.surfaceY, balls: balls)
            let recorder = try XCTUnwrap(prediction.recorder)
            let playback = TrajectoryPlayback(recorder: recorder, surfaceY: y)
            XCTAssertGreaterThan(playback.duration, 0)
            if mode == "pocket" {
                XCTAssertTrue(playback.willBePocketed(ShotInput.cueBallName))
                guard playback.willBePocketed(ShotInput.cueBallName) else {
                    throw NSError(domain: "V62PocketFixture", code: pocketIndex ?? 5,
                                  userInfo: [NSLocalizedDescriptionKey: "Baseline shot did not pot; stop image generation"])
                }
            }
            let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
            renderer.scene = s; renderer.pointOfView = s.cameraNode
            renderer.autoenablesDefaultLighting = false
            let contactUpdate = contactPrototype ? dynamicContactPrototype(s, presentation: true) : nil
            let contactDelegate = contactUpdate.map { update in RenderContactFrameUpdater { update(true) } }
            let ballUpdate = ballOcclusion ? try installBallOcclusionPrototype(s) : nil
            _ = ballUpdate?(false)
            let ballDelegate = ballUpdate.map { update in RenderContactFrameUpdater {
                s.contactOcclusion?.renderer(renderer, didApplyAnimationsAtTime: 0)
                _ = update(true)
            } }
            renderer.delegate = ballDelegate ?? contactDelegate ?? s.contactOcclusion
            let size = highResolution ? CGSize(width: 1176, height: 2000) : CGSize(width: 588, height: 1000)
            _ = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
            if pocketCloseup {
                let projected = renderer.projectPoint(SCNVector3(pocket.x, s.surfaceY, pocket.z))
                XCTAssertEqual(projected.x, Float(size.width / 2), accuracy: 1)
                XCTAssertEqual(projected.y, Float(size.height / 2), accuracy: 1)
            }
            for name in playback.ballNames {
                let node = try XCTUnwrap(s.allBallNodes[name])
                if let action = playback.action(for: node, ballName: name, removeOnPocket: false) {
                    node.runAction(action)
                }
            }
            let dir = directory.appendingPathComponent("\(outputPrefix)motion/\(mode)")
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let duration = Double(playback.duration) + TrajectoryPlayback.pocketSettleDuration + 0.15
            let samples = Int(ceil(duration * 60))
            let start = cue.position
            var rows: [[String: Any]] = []
            for frame in 0...samples {
                let time = Double(frame) / 60
                let shot = renderer.snapshot(atTime: time, with: size, antialiasingMode: .multisampling4X)
                if highResolution || frame % 2 == 0 {
                    try XCTUnwrap(shot.pngData()).write(to: dir.appendingPathComponent(String(format:"%05d.png", frame / (highResolution ? 1 : 2))))
                    rows.append(["t":time, "cue":[cue.presentation.position.x,cue.presentation.position.y,cue.presentation.position.z],
                                 "opacity":cue.presentation.opacity])
                }
            }
            XCTAssertGreaterThan(simd_distance(SIMD3(start.x,start.y,start.z), cue.simdPosition), 0.001)
            if mode == "pocket" { XCTAssertLessThan(cue.presentation.opacity, 0.01) }
            if pocketIndex != nil {
                s.showBall(key: "cueBall", scenePosition: start)
                XCTAssertNotNil(cue.parent)
                XCTAssertFalse(cue.isHidden)
                XCTAssertEqual(cue.opacity, 1)
                XCTAssertEqual(cue.position.y, y, accuracy: 0.000001)
                let resetShot = renderer.snapshot(atTime: duration + 1, with: size, antialiasingMode: .multisampling4X)
                XCTAssertEqual(cue.presentation.opacity, 1)
                XCTAssertEqual(cue.presentation.position.y, y, accuracy: 0.000001)
                try XCTUnwrap(resetShot.pngData()).write(to: dir.appendingPathComponent("reset.png"))
            }
            withExtendedLifetime(contactDelegate) {}
            withExtendedLifetime(ballDelegate) {}
            try JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys])
                .write(to: dir.appendingPathComponent("samples.json"))
        }
    }

    func testRadialBallNormals() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for radial in [false, true] {
            let s = try scene(mobile: true)
            if radial {
                for ball in s.allBallNodes.values {
                    ball.enumerateChildNodes { node, _ in
                        guard let geometry = node.geometry else { return }
                        let (low,high) = geometry.boundingBox
                        let center = (SIMD3<Float>(low.x,low.y,low.z) + SIMD3<Float>(high.x,high.y,high.z)) / 2
                        for material in geometry.materials {
                            material.shaderModifiers = [.geometry: "#pragma body\n_geometry.normal = normalize(_geometry.position.xyz - float3(\(center.x),\(center.y),\(center.z)));"]
                        }
                    }
                }
            }
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "normals/\(radial ? "radial" : "original")")
        }
    }

    func testBroadBounceReferenceStudy() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let url = directory.appendingPathComponent("broad-bounce.hdr")
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        for variant in 0...2 {
            let s = try scene(mobile: true)
            if variant > 0 { s.lightingEnvironment.contents = url }
            if variant == 2 {
                s.rootNode.enumerateChildNodes { node, _ in
                    if node.light?.castsShadow == true { node.light?.intensity = 4 }
                }
            }
            try capture(s, name: "compare/V\(variant)-page")
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/V\(variant)-detail")
        }
    }

    func testEnvironmentDominantResponse() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let url = directory.appendingPathComponent("broad-bounce.hdr")
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        for (index, intensity) in [CGFloat(0.35), 1, 2].enumerated() {
            let s = try scene(mobile: true)
            s.lightingEnvironment.contents = url
            s.lightingEnvironment.intensity = intensity
            s.rootNode.enumerateChildNodes { node,_ in
                if node.light?.castsShadow == true { node.light?.intensity = 4 }
            }
            try capture(s, name: "compare/E\(index)-page")
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/E\(index)-detail")
        }
    }

    func testEnvironmentContactOcclusion() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let url = directory.appendingPathComponent("broad-bounce.hdr")
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        for (index, strength) in [CGFloat(0), 1, 2].enumerated() {
            let s = try scene(mobile: true)
            s.lightingEnvironment.contents = url
            s.lightingEnvironment.intensity = 1
            s.rootNode.enumerateChildNodes { node,_ in
                if node.light?.castsShadow == true { node.light?.intensity = 4 }
            }
            let camera = try XCTUnwrap(s.cameraNode.camera)
            camera.screenSpaceAmbientOcclusionIntensity = strength
            camera.screenSpaceAmbientOcclusionRadius = CGFloat(AngleSceneCalculator.ballRadius * 2)
            camera.screenSpaceAmbientOcclusionBias = 0.001
            camera.screenSpaceAmbientOcclusionDepthThreshold = 0.03
            camera.screenSpaceAmbientOcclusionNormalThreshold = 0.2
            try capture(s, name: "compare/O\(index)-page")
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/O\(index)-detail")
        }
    }

    func testImportedOcclusionChannelWithSSAO() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let url = directory.appendingPathComponent("broad-bounce.hdr")
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        for index in 0...2 {
            let s = try scene(mobile: true)
            s.lightingEnvironment.contents = url
            s.lightingEnvironment.intensity = 1
            s.rootNode.enumerateChildNodes { node,_ in
                if node.light?.castsShadow == true { node.light?.intensity = 4 }
                if index > 0 {
                    for material in node.geometry?.materials ?? [] {
                        material.ambientOcclusion.contents = index == 1 ? (Float(1) as Any) : (UIColor.white as Any)
                    }
                }
            }
            let camera = try XCTUnwrap(s.cameraNode.camera)
            camera.screenSpaceAmbientOcclusionIntensity = 1
            camera.screenSpaceAmbientOcclusionRadius = CGFloat(AngleSceneCalculator.ballRadius * 2)
            camera.screenSpaceAmbientOcclusionBias = 0.001
            camera.screenSpaceAmbientOcclusionDepthThreshold = 0.03
            camera.screenSpaceAmbientOcclusionNormalThreshold = 0.2
            try capture(s, name: "compare/A\(index)-page")
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/A\(index)-detail")
        }
    }

    func testOcclusionRendererWarmup() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let s = try scene(mobile: true)
        let url = directory.appendingPathComponent("broad-bounce.hdr")
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        s.lightingEnvironment.contents = url
        s.lightingEnvironment.intensity = 1
        s.rootNode.enumerateChildNodes { node,_ in
            if node.light?.castsShadow == true { node.light?.intensity = 4 }
        }
        let c = try XCTUnwrap(s.cameraNode.camera)
        c.screenSpaceAmbientOcclusionIntensity = 1
        c.screenSpaceAmbientOcclusionRadius = CGFloat(AngleSceneCalculator.ballRadius * 2)
        c.screenSpaceAmbientOcclusionBias = 0.001
        c.screenSpaceAmbientOcclusionDepthThreshold = 0.03
        c.screenSpaceAmbientOcclusionNormalThreshold = 0.2
        let r = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        r.scene = s; r.pointOfView = s.cameraNode; r.autoenablesDefaultLighting = false
        XCTAssertTrue(r.prepare(s, shouldAbortBlock: nil))
        for frame in 0...60 {
            let shot = r.snapshot(atTime: Double(frame)/60, with: CGSize(width:1176,height:2000), antialiasingMode: .multisampling4X)
            if [0,30,60].contains(frame) {
                try XCTUnwrap(shot.pngData()).write(to: directory.appendingPathComponent("frame-\(frame).png"))
            }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
    }

    func testOcclusionPipelineThreshold() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (index, intensity) in [CGFloat(0), 0.001, 0.1].enumerated() {
            let s = try scene(mobile: true)
            let url = directory.appendingPathComponent("broad-bounce.hdr")
            XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
            s.lightingEnvironment.contents = url
            s.lightingEnvironment.intensity = 1
            s.rootNode.enumerateChildNodes { node, _ in
                if node.light?.castsShadow == true { node.light?.intensity = 4 }
            }
            let c = try XCTUnwrap(s.cameraNode.camera)
            c.screenSpaceAmbientOcclusionIntensity = intensity
            c.screenSpaceAmbientOcclusionRadius = CGFloat(AngleSceneCalculator.ballRadius * 2)
            c.screenSpaceAmbientOcclusionBias = 0.001
            c.screenSpaceAmbientOcclusionDepthThreshold = 0.03
            c.screenSpaceAmbientOcclusionNormalThreshold = 0.2
            try capture(s, name: "compare/T\(index)-page")
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/T\(index)-detail")
        }
    }

    func testOcclusionCanonicalSphereControl() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for replaceMesh in [false, true] {
            let s = try scene(mobile: true)
            s.lightingEnvironment.contents = directory.appendingPathComponent("broad-bounce.hdr")
            s.lightingEnvironment.intensity = 1
            s.rootNode.enumerateChildNodes { node, _ in
                if node.light?.castsShadow == true { node.light?.intensity = 4 }
            }
            let c = try XCTUnwrap(s.cameraNode.camera)
            c.screenSpaceAmbientOcclusionIntensity = 0.1
            c.screenSpaceAmbientOcclusionRadius = CGFloat(AngleSceneCalculator.ballRadius * 2)
            c.screenSpaceAmbientOcclusionBias = 0.001
            c.screenSpaceAmbientOcclusionDepthThreshold = 0.03
            c.screenSpaceAmbientOcclusionNormalThreshold = 0.2
            if replaceMesh {
                for node in s.allBallNodes.values where !node.isHidden {
                    var sourceMaterial = node.geometry?.firstMaterial
                    node.enumerateChildNodes { child, _ in
                        if sourceMaterial == nil { sourceMaterial = child.geometry?.firstMaterial }
                    }
                    let sphere = SCNSphere(radius: CGFloat(AngleSceneCalculator.ballRadius))
                    sphere.segmentCount = 96
                    sphere.firstMaterial = try XCTUnwrap(sourceMaterial?.copy() as? SCNMaterial)
                    let control = SCNNode(geometry: sphere)
                    control.position = node.worldPosition
                    s.rootNode.addChildNode(control)
                    node.isHidden = true
                }
            }
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: replaceMesh ? "compare/canonical-detail" : "compare/imported-detail")
        }
    }

    func testAnalyticContactOcclusionStudy() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for mode in 0...2 {
            let s = try scene(mobile: true)
            s.lightingEnvironment.contents = directory.appendingPathComponent("broad-bounce.hdr")
            s.lightingEnvironment.intensity = 0.7
            s.rootNode.enumerateChildNodes { node, _ in
                if node.light?.castsShadow == true { node.light?.intensity = 8 }
            }
            if mode > 0 {
                // Diagnostic only: isotropic hemisphere visibility of tangent spheres.
                // Coordinates come from the rendered balls; no camera or physics offsets.
                var shader = "#pragma body\nfloat3 contactWorld = (scn_frame.inverseViewTransform * float4(_surface.position, 1.0)).xyz;\nfloat contactVisibility = 1.0;\n"
                let radius = AngleSceneCalculator.ballRadius
                for node in s.allBallNodes.values where !node.isHidden && node.opacity > 0 {
                    let p = node.worldPosition
                    let height = max(radius, p.y - s.surfaceY)
                    shader += "{ float2 offset = contactWorld.xz - float2(\(p.x), \(p.z)); float distanceSquared = dot(offset, offset) + \(height * height); contactVisibility *= 1.0 - 0.85 * \(radius * radius * height) / pow(distanceSquared, 1.5); }\n"
                }
                shader += mode == 1 ? "_surface.ambientOcclusion = contactVisibility;" : "_surface.diffuse.rgb *= contactVisibility;"
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                        var modifiers = material.shaderModifiers ?? [:]
                        modifiers[.surface] = shader
                        material.shaderModifiers = modifiers
                    }
                }
            }
            try capture(s, name: "compare/C\(mode)-page")
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/C\(mode)-detail")
        }
    }

    private func dynamicContactPrototype(_ s: AngleTrainingScene, presentation: Bool = false) -> (Bool) -> Void {
        let slots = s.allBallNodes.sorted { $0.key < $1.key }.map(\.value)
        let radius = AngleSceneCalculator.ballRadius
        var shader = "#pragma arguments\n"
        for i in slots.indices { shader += "float4 contactBall\(i);\n" }
        shader += "#pragma body\nfloat3 contactWorld = (scn_frame.inverseViewTransform * float4(_surface.position, 1.0)).xyz;\nfloat contactVisibility = 1.0;\n"
        for i in slots.indices {
            shader += """
            if (contactBall\(i).w > 0.0) {
                float2 offset = contactWorld.xz - contactBall\(i).xy;
                float inverseDistance = rsqrt(dot(offset, offset) + contactBall\(i).z * contactBall\(i).z);
                contactVisibility *= 1.0 - contactBall\(i).w * \(radius * radius) * contactBall\(i).z * inverseDistance * inverseDistance * inverseDistance;
            }

            """
        }
        shader += "_surface.ambientOcclusion = contactVisibility;"
        var targets: [SCNMaterial] = []
        s.tableNode?.enumerateChildNodes { node, _ in
            for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                var modifiers = material.shaderModifiers ?? [:]
                modifiers[.surface] = shader
                material.shaderModifiers = modifiers
                targets.append(material)
            }
        }
        return { enabled in
            SCNTransaction.begin()
            SCNTransaction.disableActions = true
            for (i, node) in slots.enumerated() {
                let rendered = presentation ? node.presentation : node
                let p = rendered.worldPosition
                let h = p.y - s.surfaceY
                let weight = enabled && !node.isHidden ? 0.85 * Float(rendered.opacity) * min(1, max(0, h / radius)) : 0
                let value = NSValue(scnVector4: SCNVector4(p.x, p.z, max(radius, h), weight))
                for material in targets { material.setValue(value, forKey: "contactBall\(i)") }
            }
            SCNTransaction.commit()
        }
    }

    func testDynamicContactPrototype() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let s = try scene(mobile: true)
        s.lightingEnvironment.contents = directory.appendingPathComponent("broad-bounce.hdr")
        s.lightingEnvironment.intensity = 0.7
        s.rootNode.enumerateChildNodes { node, _ in
            if node.light?.castsShadow == true { node.light?.intensity = 8 }
        }
        let update = dynamicContactPrototype(s)
        let cue = try XCTUnwrap(s.allBallNodes["cueBall"])
        let y = s.surfaceY + AngleSceneCalculator.ballRadius
        for state in ["initial", "moved", "faded", "hidden", "sixteen"] {
            switch state {
            case "moved": cue.position = SCNVector3(-0.15, y, -0.16)
            case "faded": cue.opacity = 0.25
            case "hidden": cue.isHidden = true
            case "sixteen":
                for (i, key) in s.allBallNodes.keys.sorted().enumerated() {
                    s.showBall(key: key, scenePosition: SCNVector3(Float(i / 4) * 0.16 - 0.30, y, Float(i % 4) * 0.14 - 0.21))
                }
            default: break
            }
            for enabled in [false, true] {
                update(enabled)
                try capture(s, name: "compare/\(state)-\(enabled ? "on" : "off")")
            }
        }
    }

    func testUniformNormalMaterialControl() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for clear in [false, true] {
            let s = try scene(mobile: true)
            s.lightingEnvironment.contents = directory.appendingPathComponent("broad-bounce.hdr")
            s.lightingEnvironment.intensity = 0.7
            var cleared: [String] = []
            s.rootNode.enumerateChildNodes { node, _ in
                if node.light?.castsShadow == true { node.light?.intensity = 8 }
                if clear {
                    for material in node.geometry?.materials ?? [] where material.normal.contents is UIColor {
                        cleared.append(material.name ?? "unnamed")
                        material.normal.contents = nil
                        material.normal.intensity = 0
                    }
                }
            }
            dynamicContactPrototype(s)(true)
            try capture(s, name: "compare/\(clear ? "geometric" : "imported")-page")
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/\(clear ? "geometric" : "imported")-detail")
            if clear {
                try JSONSerialization.data(withJSONObject: cleared, options: [.prettyPrinted]).write(to: directory.appendingPathComponent("cleared-materials.json"))
            }
        }
    }

    func testClothAlbedoSeparation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for variant in 0...2 {
            let s = try scene(mobile: true)
            s.lightingEnvironment.contents = directory.appendingPathComponent("broad-bounce.hdr")
            s.lightingEnvironment.intensity = 0.7
            s.rootNode.enumerateChildNodes { node, _ in
                if node.light?.castsShadow == true { node.light?.intensity = 8 }
                for material in node.geometry?.materials ?? [] where material.name == "TaiNi" && variant > 0 {
                    material.diffuse.contents = variant == 1
                        ? UIColor(red: 0.11, green: 0.40, blue: 0.29, alpha: 1)
                        : UIColor(white: 0.40, alpha: 1)
                }
            }
            dynamicContactPrototype(s)(true)
            try capture(s, name: "compare/P\(variant)-page")
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/P\(variant)-detail")
        }
    }

    func testBallHighlightSeparation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for variant in 0...3 {
            let s = try scene(mobile: true)
            materials(s) { material in
                if variant == 1 { material.roughness.contents = Float(0.035) }
                if variant == 2 { material.roughness.contents = Float(0.25) }
                if variant == 3 {
                    material.shaderModifiers = [.surface: "#pragma body\n_surface.diffuse.rgb *= 0.7;"]
                }
            }
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/H\(variant)-detail")
        }
    }

    func testPrintedMarkPlaneAudit() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let s = try scene(mobile: true)
        var report: [[String: Any]] = []
        var nodes: [SCNNode] = []
        s.tableNode?.enumerateChildNodes { node, _ in nodes.append(node) }
        for node in nodes {
            guard let g = node.geometry,
                  let sourceIndex = g.sources.firstIndex(where: { $0.semantic == .vertex }) else { continue }
            let source = g.sources[sourceIndex]
            guard source.usesFloatComponents, source.bytesPerComponent == 4 else { continue }
            let channel = g.geometrySourceChannels?[sourceIndex].intValue ?? 0
            for (index, element) in g.elements.enumerated() where g.materials[index % g.materials.count].name == "White" {
                var heights: [String: Int] = [:]
                for face in try PocketLeatherMesh.decode(element) {
                    for offset in stride(from: channel, to: face.count, by: element.indicesChannelCount) {
                        let vertex = Int(face[offset])
                        let p: SCNVector3 = source.data.withUnsafeBytes { bytes in
                            let start = source.dataOffset + vertex * source.dataStride
                            return SCNVector3(bytes.loadUnaligned(fromByteOffset: start, as: Float.self),
                                              bytes.loadUnaligned(fromByteOffset: start + 4, as: Float.self),
                                              bytes.loadUnaligned(fromByteOffset: start + 8, as: Float.self))
                        }
                        let world = node.convertPosition(p, to: s.rootNode)
                        heights[String(format: "%.9f", world.y), default: 0] += 1
                    }
                }
                report.append(["node": node.name ?? "unnamed", "worldVertexHeights": heights])
            }
        }
        report.append(["clothPlane": try XCTUnwrap(MobileClothAlignment.measuredBedY(in: s))])
        try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]).write(to: directory.appendingPathComponent("mark-heights.json"))
    }

    func testBallAlbedoRefinement() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for scale in [Float(1), 0.85] {
            let s = try scene(mobile: true)
            materials(s) { $0.shaderModifiers = [.surface: "#pragma body\n_surface.diffuse.rgb *= \(scale);"] }
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/albedo-\(scale)")
        }
    }

    func testBakedRailOcclusion() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let s = try scene(mobile: true)
        let table = try XCTUnwrap(s.tableNode)
        let width = 128, height = 64, rays = 32
        let halfX = AngleSceneCalculator.innerLength / 2
        let halfZ = AngleSceneCalculator.innerWidth / 2
        var pixels = [UInt8](repeating: 255, count: width * height)
        for y in 0..<height {
            for x in 0..<width {
                let origin = SCNVector3((Float(x) + 0.5) / Float(width) * 2 * halfX - halfX,
                                       s.surfaceY + 0.0001,
                                       (Float(y) + 0.5) / Float(height) * 2 * halfZ - halfZ)
                var hits = 0
                for ray in 0..<rays {
                    let u = (Float(ray) + 0.5) / Float(rays)
                    let phi = Float(ray) * 2.39996323
                    let d = SCNVector3(sqrt(u) * cos(phi), sqrt(1-u), sqrt(u) * sin(phi))
                    let end = SCNVector3(origin.x + d.x * 0.25, origin.y + d.y * 0.25, origin.z + d.z * 0.25)
                    let a = table.convertPosition(origin, from: s.rootNode)
                    let b = table.convertPosition(end, from: s.rootNode)
                    if !table.hitTestWithSegment(from: a, to: b, options: [SCNHitTestOption.backFaceCulling.rawValue: false, SCNHitTestOption.searchMode.rawValue: SCNHitTestSearchMode.any.rawValue]).isEmpty { hits += 1 }
                }
                pixels[y * width + x] = UInt8(round(Float(rays - hits) / Float(rays) * 255))
            }
        }
        let data = Data(pixels.flatMap { [$0, $0, $0, UInt8(255)] })
        let provider = try XCTUnwrap(CGDataProvider(data: data as CFData))
        let cg = try XCTUnwrap(CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider,
            decode: nil, shouldInterpolate: true, intent: .defaultIntent))
        let texture = UIImage(cgImage: cg)
        try XCTUnwrap(texture.pngData()).write(to: directory.appendingPathComponent("rail-occlusion.png"))
        try capture(s, name: "compare/without-page")
        table.enumerateChildNodes { node, _ in
            for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                var modifiers = material.shaderModifiers ?? [:]
                guard var surface = modifiers[.surface] else { continue }
                surface = surface.replacingOccurrences(of: "#pragma arguments", with: "#pragma arguments\ntexture2d<float> bakedRailAO;")
                surface += """

                if (abs(contactWorld.y - \(s.surfaceY)) < 0.0005) {
                    constexpr sampler railSampler(coord::normalized, address::clamp_to_edge, filter::linear);
                    float2 railUV = (contactWorld.xz + float2(\(halfX), \(halfZ))) / float2(\(2 * halfX), \(2 * halfZ));
                    _surface.ambientOcclusion *= bakedRailAO.sample(railSampler, railUV).r;
                }
                """
                modifiers[.surface] = surface
                material.shaderModifiers = modifiers
                material.setValue(SCNMaterialProperty(contents: texture), forKey: "bakedRailAO")
            }
        }
        try capture(s, name: "compare/with-page")
    }

    func testRailSurfaceHeightAudit() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let s = try scene(mobile: true)
        let table = try XCTUnwrap(s.tableNode)
        var rows: [[String: Any]] = []
        for x in stride(from: Float(-1.36), through: -1.05, by: 0.01) {
            let a = table.convertPosition(SCNVector3(x, 1.1, 0), from: s.rootNode)
            let b = table.convertPosition(SCNVector3(x, 0.7, 0), from: s.rootNode)
            if let hit = table.hitTestWithSegment(from: a, to: b, options: [SCNHitTestOption.searchMode.rawValue: SCNHitTestSearchMode.closest.rawValue]).first {
                let p = hit.worldCoordinates, n = hit.worldNormal
                let materials = hit.node.geometry?.materials ?? []
                rows.append(["x": x, "y": p.y, "normal": [n.x,n.y,n.z],
                    "material": materials.isEmpty ? "none" : (materials[hit.geometryIndex % materials.count].name ?? "unnamed")])
            }
        }
        try JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted,.sortedKeys]).write(to: directory.appendingPathComponent("front-profile.json"))
        table.enumerateChildNodes { node, _ in
            for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                var modifiers = material.shaderModifiers ?? [:]
                modifiers[.fragment] = """
                #pragma body
                float height = (scn_frame.inverseViewTransform * float4(_surface.position, 1.0)).y;
                _output.color.rgb = abs(height - \(s.surfaceY)) < 0.0005 ? float3(0,1,0) : float3(1,0,0);
                """
                material.shaderModifiers = modifiers
            }
        }
        try capture(s, name: "height-classification")
    }

    /// Diagnostic ablation: identify which light flattens cloth and pocket interiors.
    /// No production settings are changed by this experiment.
    /// Low-cost grazing response study for cloth fibers, not an accepted BRDF.
    func testClothSurfaceDetailIsolation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (name, normal) in [("current", 0.65), ("flat", 0.0), ("soft", 0.25), ("strong", 1.0)] {
            let s = try scene(mobile: true)
            s.tableNode?.enumerateChildNodes { node, _ in
                for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                    material.normal.intensity = CGFloat(normal)
                }
            }
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name:"compare/\(name)-detail")
            s.cameraRig?.handleObservationPan(deltaX: 180)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name:"compare/\(name)-orbit")
        }
    }

    /// Inspect the final shaded normal directly, bypassing lighting and albedo.
    /// Separate the substrate and varnish using SceneKit's native coat lobe.
    /// Reference screenshot color is uncalibrated; these are visual candidates only.
    /// Compensate the table albedo for reduced upper-environment irradiance.
    /// White is shared by inlays, markings and nets: inspect all visible uses.
    func testInlayReflectanceIsolation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for enabled in [false, true] {
            let s = try scene(mobile: true)
            if enabled {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] where material.name == "White" {
                        var modifiers = material.shaderModifiers ?? [:]
                        modifiers[.surface] = (modifiers[.surface] ?? "#pragma body") + """

                        float inlayY = (scn_frame.inverseViewTransform * float4(_surface.position, 1.0)).y;
                        if (inlayY > 0.82) { _surface.diffuse.rgb *= 0.6; }
                        """
                        material.shaderModifiers = modifiers
                    }
                }
            }
            s.cameraRig?.handleObservationPinch(scale: 0.5)
            for view in 0..<8 {
                if view > 0 { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(enabled ? "inlay" : "current")-orbit-\(view)")
            }
        }
    }

    func testWhiteMaterialResponse() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for name in ["current", "rough", "lowerAlbedo"] {
            let s = try scene(mobile: true)
            s.tableNode?.enumerateChildNodes { node, _ in
                for material in node.geometry?.materials ?? [] where material.name == "White" {
                    print("WHITE_MATERIAL", name, material.lightingModel, String(describing: material.diffuse.contents), String(describing: material.emission.contents), String(describing: material.roughness.contents))
                    if name == "rough" { material.roughness.contents = Float(0.75) }
                    if name == "lowerAlbedo" {
                        var modifiers = material.shaderModifiers ?? [:]
                        modifiers[.surface] = (modifiers[.surface] ?? "#pragma body") + "\n_surface.diffuse.rgb *= 0.6;"
                        material.shaderModifiers = modifiers
                    }
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testMaterialLightingBalance() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (name, environment, intensity) in [("current", "", 0.7), ("balanced", "bounce55", 0.35), ("moderate", "bounce35", 0.45)] {
            let s = try scene(mobile: true)
            if name != "current" {
                let url = directory.appendingPathComponent("\(environment).hdr")
                XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
                s.lightingEnvironment.contents = url
                s.lightingEnvironment.intensity = CGFloat(intensity)
                let compensation = 0.7 / intensity
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] where ["TaiNi", "Wood", "BlackWood"].contains(material.name ?? "") {
                        var modifiers = material.shaderModifiers ?? [:]
                        modifiers[.surface] = (modifiers[.surface] ?? "#pragma body") + "\n_surface.diffuse.rgb = min(_surface.diffuse.rgb * \(compensation), float3(1));"
                        material.shaderModifiers = modifiers
                    }
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testCueIvoryResponse() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (name, tint) in [("current", "1,1,1"), ("softIvory", "1,0.955,0.81"), ("ivory", "1,0.91,0.62")] {
            let s = try scene(mobile: true)
            let cue = try XCTUnwrap(s.cueBallNode)
            func apply(_ node: SCNNode) {
                for material in node.geometry?.materials ?? [] {
                    var modifiers = material.shaderModifiers ?? [:]
                    modifiers[.surface] = """
                    #pragma body
                    _surface.diffuse.rgb *= float3(\(tint));
                    """
                    material.shaderModifiers = modifiers
                }
            }
            apply(cue)
            cue.enumerateChildNodes { node, _ in apply(node) }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testWoodTextureReuse() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for name in ["current", "reusedWood"] {
            let s = try scene(mobile: true)
            if name != "current" {
                var woodContents: Any?
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] where material.name == "Wood" {
                        woodContents = material.diffuse.contents
                    }
                }
                let contents = try XCTUnwrap(woodContents)
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] where material.name == "BlackWood" {
                        material.diffuse.contents = contents
                        var modifiers = material.shaderModifiers ?? [:]
                        modifiers[.surface] = """
                        #pragma body
                        _surface.diffuse.rgb *= float3(0.35407753,0.41952911,0.38761742);
                        """
                        material.shaderModifiers = modifiers
                    }
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testWoodLayeredVarnish() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (name, coat) in [("current", 0.0), ("coatHalf", 0.5), ("coatFull", 1.0)] {
            let s = try scene(mobile: true)
            if coat > 0 {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] where ["Wood", "BlackWood"].contains(material.name ?? "") {
                        material.roughness.contents = Float(0.45)
                        material.clearCoat.contents = Float(coat)
                        material.clearCoatRoughness.contents = Float(0.12)
                    }
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testOffsetEnvironmentSource() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for name in ["current", "offset-positive", "offset-negative"] {
            let s = try scene(mobile: true)
            if name != "current" {
                let url = directory.appendingPathComponent("\(name).hdr")
                XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
                s.lightingEnvironment.contents = url
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testBalancedBallBounce() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for name in ["current", "bounce35", "bounce55"] {
            let s = try scene(mobile: true)
            if name != "current" {
                let url = directory.appendingPathComponent("\(name).hdr")
                XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
                s.lightingEnvironment.contents = url
                materials(s) { material in
                    var modifiers = material.shaderModifiers ?? [:]
                    modifiers[.surface] = """
                    #pragma body
                    _surface.diffuse.rgb *= 0.8;
                    """
                    material.shaderModifiers = modifiers
                }
            }
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/\(name)-detail")
            s.cameraRig?.handleObservationPan(deltaX: 180)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/\(name)-orbit")
        }
    }

    func testBallDiffuseReflectance() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (name, scale) in [("current", 1.0), ("reflectance80", 0.8), ("reflectance65", 0.65)] {
            let s = try scene(mobile: true)
            materials(s) { material in
                var modifiers = material.shaderModifiers ?? [:]
                modifiers[.surface] = """
                #pragma body
                _surface.diffuse.rgb *= \(scale);
                """
                material.shaderModifiers = modifiers
            }
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/\(name)-detail")
            s.cameraRig?.handleObservationPan(deltaX: 180)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/\(name)-orbit")
        }
    }

    func testFiniteIlluminationConsistency() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let data = try Data(contentsOf: directory.appendingPathComponent("field.json"))
        let record = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let variants = try XCTUnwrap(record["variants"] as? [String: [String: Any]])
        let c = try XCTUnwrap(variants["near"]?["coefficients"] as? [Double])
        for mode in ["current", "cloth", "shared"] {
            let s = try scene(mobile: true)
            func apply(_ material: SCNMaterial) {
                var modifiers = material.shaderModifiers ?? [:]
                modifiers[.surface] = (modifiers[.surface] ?? "#pragma body") + """

                float3 finiteWorld = (scn_frame.inverseViewTransform * float4(_surface.position,1)).xyz;
                float fx2 = finiteWorld.x*finiteWorld.x, fz2 = finiteWorld.z*finiteWorld.z;
                float finiteGain = \(c[0]) + \(c[1])*fx2 + \(c[2])*fz2 + \(c[3])*fx2*fx2 + \(c[4])*fx2*fz2 + \(c[5])*fz2*fz2;
                float heightBlend = smoothstep(0.70,0.79,finiteWorld.y);
                _surface.diffuse.rgb *= mix(1.0,clamp(finiteGain,0.4,1.6),heightBlend);
                """
                material.shaderModifiers = modifiers
            }
            if mode != "current" {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] {
                        let selected = mode == "cloth" ? material.name == "TaiNi" : ["TaiNi","Wood","BlackWood","Leather","White"].contains(material.name ?? "")
                        if selected { apply(material) }
                    }
                }
                if mode == "shared" { materials(s, body: apply) }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(mode)-\(view)")
            }
        }
    }

    func testFiniteClothIllumination() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let data = try Data(contentsOf: directory.appendingPathComponent("field.json"))
        let record = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let variants = try XCTUnwrap(record["variants"] as? [String: [String: Any]])
        for name in ["current", "high", "near"] {
            let s = try scene(mobile: true)
            if name != "current" {
                let coefficients = try XCTUnwrap(variants[name]?["coefficients"] as? [Double])
                XCTAssertEqual(coefficients.count, 6)
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                        var modifiers = material.shaderModifiers ?? [:]
                        modifiers[.surface] = (modifiers[.surface] ?? "#pragma body") + """

                        float3 finiteWorld = (scn_frame.inverseViewTransform * float4(_surface.position,1)).xyz;
                        float fx2 = finiteWorld.x * finiteWorld.x, fz2 = finiteWorld.z * finiteWorld.z;
                        float finiteGain = \(coefficients[0]) + \(coefficients[1])*fx2 + \(coefficients[2])*fz2 + \(coefficients[3])*fx2*fx2 + \(coefficients[4])*fx2*fz2 + \(coefficients[5])*fz2*fz2;
                        _surface.diffuse.rgb *= clamp(finiteGain, 0.4, 1.6);
                        """
                        material.shaderModifiers = modifiers
                    }
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    /// S90: isolate the candidate's second cloth darkening stage. Diagnostic only.
    func testClothMultiplyIsolation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for name in ["current", "neutral-multiply", "albedo-only"] {
            let s = try scene(mobile: true)
            s.tableNode?.enumerateChildNodes { node, _ in
                for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                    material.multiply.contents = name == "current" ? UIColor(white: 0.68, alpha: 1) : UIColor.white
                    if name == "albedo-only" {
                        // Preserve the same linear diffuse product; remove multiply
                        // from the rest of the material response for comparison.
                        func linear(_ x: Double) -> Double { x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
                        func srgb(_ x: Double) -> CGFloat { CGFloat(x <= 0.0031308 ? x * 12.92 : 1.055 * pow(x, 1 / 2.4) - 0.055) }
                        let tint = linear(0.68)
                        material.diffuse.contents = UIColor(red: srgb(linear(0.11) * tint), green: srgb(linear(0.40) * tint), blue: srgb(linear(0.29) * tint), alpha: 1)
                    }
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testTwinSourcePalette() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for name in ["current", "twin"] {
            let s = try scene(mobile: true)
            if name == "twin" {
                let url = directory.appendingPathComponent("twin.hdr")
                XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
                s.lightingEnvironment.contents = url
                materials(s) { $0.roughness.contents = Float(0.05) }
            }
            let y = s.surfaceY + AngleSceneCalculator.ballRadius
            for (index, key) in s.allBallNodes.keys.sorted().enumerated() {
                s.showBall(key: key, scenePosition: SCNVector3(Float(index / 4) * 0.20 - 0.30, y, Float(index % 4) * 0.18 - 0.27))
            }
            for angle in 0..<4 {
                if angle > 0 { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "palette/\(name)-angle\(angle)")
            }
        }
    }

    func testTwinSourceRoughness() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (name, roughness) in [("current", 0.10), ("twin-005", 0.05), ("twin-002", 0.02)] {
            let s = try scene(mobile: true)
            if name != "current" {
                let url = directory.appendingPathComponent("twin.hdr")
                XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
                s.lightingEnvironment.contents = url
                materials(s) { $0.roughness.contents = Float(roughness) }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "roughness/\(name)-\(view)")
            }
        }
    }

    func testTwinSourceReflection() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for name in ["single", "twin", "cross"] {
            let s = try scene(mobile: true)
            let url = directory.appendingPathComponent("\(name).hdr")
            XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
            s.lightingEnvironment.contents = url
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testStructuredEnvironmentPalette() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for name in ["current", "walls4"] {
            let s = try scene(mobile: true)
            if name != "current" {
                let url = directory.appendingPathComponent("walls4.hdr")
                XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
                s.lightingEnvironment.contents = url
            }
            let y = s.surfaceY + AngleSceneCalculator.ballRadius
            for (index, key) in s.allBallNodes.keys.sorted().enumerated() {
                s.showBall(key: key, scenePosition: SCNVector3(Float(index / 4) * 0.20 - 0.30, y, Float(index % 4) * 0.18 - 0.27))
            }
            for angle in 0..<4 {
                if angle > 0 { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-angle\(angle)")
            }
        }
    }

    private func diagnosticCubeTexture(name: String) throws -> MTLTexture {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let descriptor = MTLTextureDescriptor.textureCubeDescriptor(pixelFormat: .rgba16Float, size: 128, mipmapped: true)
        descriptor.storageMode = .shared
        descriptor.usage = .shaderRead
        let texture = try XCTUnwrap(device.makeTexture(descriptor: descriptor))
        let data = try Data(contentsOf: directory.appendingPathComponent("\(name).rgba16f"))
        XCTAssertEqual(data.count, 1048560)
        var offset = 0
        data.withUnsafeBytes { bytes in
            for face in 0..<6 {
                for level in 0..<8 {
                    let size = max(1, 128 >> level)
                    let count = size * size * 8
                    texture.replace(region: MTLRegionMake2D(0, 0, size, size), mipmapLevel: level, slice: face,
                                    withBytes: bytes.baseAddress!.advanced(by: offset), bytesPerRow: size * 8, bytesPerImage: count)
                    offset += count
                }
            }
        }
        XCTAssertEqual(offset, data.count)
        return texture
    }

    /// S123: distinguish a probe binding failure from table materials or HDR decoding.
    func testMinimalWhiteProbeBinding() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let descriptor = MTLTextureDescriptor.textureCubeDescriptor(pixelFormat: .rgba16Float, size: 16, mipmapped: true)
        descriptor.storageMode = .shared
        descriptor.usage = .shaderRead
        let cube = try XCTUnwrap(device.makeTexture(descriptor: descriptor))
        for level in 0..<cube.mipmapLevelCount {
            let size = max(1, 16 >> level)
            let pixels = [UInt16](repeating: Float16(1).bitPattern, count: size * size * 4)
            pixels.withUnsafeBytes { bytes in
                for face in 0..<6 {
                    cube.replace(region: MTLRegionMake2D(0, 0, size, size), mipmapLevel: level,
                                 slice: face, withBytes: bytes.baseAddress!, bytesPerRow: size * 8, bytesPerImage: size * size * 8)
                }
            }
        }
        let output = directory.appendingPathComponent("compare")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        for variant in ["global", "global-probe", "probe-only"] {
            let s = SCNScene()
            s.background.contents = UIColor(white: 0.1, alpha: 1)
            if variant != "probe-only" { s.lightingEnvironment.contents = cube }
            s.lightingEnvironment.intensity = 1
            let camera = SCNNode()
            camera.camera = SCNCamera()
            camera.camera?.wantsHDR = true
            camera.camera?.wantsExposureAdaptation = false
            camera.position = SCNVector3(0, 0, 5)
            s.rootNode.addChildNode(camera)
            for index in 0..<3 {
                let material = SCNMaterial()
                material.lightingModel = .physicallyBased
                material.diffuse.contents = UIColor(white: 0.5, alpha: 1)
                material.roughness.contents = Float(0.1)
                material.metalness.contents = Float(index) / 2
                let sphere = SCNSphere(radius: 0.5)
                sphere.segmentCount = 48
                sphere.firstMaterial = material
                let node = SCNNode(geometry: sphere)
                node.position.x = Float(index - 1) * 1.2
                s.rootNode.addChildNode(node)
            }
            if variant != "global" {
                let light = SCNLight()
                light.type = .probe
                light.probeType = .radiance
                light.probeUpdateType = .never
                light.probeExtents = SIMD3<Float>(repeating: 10)
                light.parallaxCorrectionEnabled = false
                try XCTUnwrap(light.probeEnvironment).contents = cube
                let probe = SCNNode()
                probe.light = light
                s.rootNode.addChildNode(probe)
            }
            let renderer = SCNRenderer(device: device, options: nil)
            renderer.scene = s
            renderer.pointOfView = camera
            renderer.autoenablesDefaultLighting = false
            var last: UIImage?
            for frame in 0..<8 {
                last = renderer.snapshot(atTime: Double(frame) / 60, with: CGSize(width: 720, height: 400), antialiasingMode: .multisampling4X)
            }
            try XCTUnwrap(last?.pngData()).write(to: output.appendingPathComponent(variant + ".png"))
            let attachment = XCTAttachment(image: try XCTUnwrap(last))
            attachment.name = "white-probe-" + variant
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }

    /// S124: distinguish a probe binding failure from table materials or HDR decoding.
    func testMinimalImageProbeBinding() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let descriptor = MTLTextureDescriptor.textureCubeDescriptor(pixelFormat: .rgba16Float, size: 16, mipmapped: true)
        descriptor.storageMode = .shared
        descriptor.usage = .shaderRead
        let cube = try XCTUnwrap(device.makeTexture(descriptor: descriptor))
        for level in 0..<cube.mipmapLevelCount {
            let size = max(1, 16 >> level)
            let pixels = [UInt16](repeating: Float16(1).bitPattern, count: size * size * 4)
            pixels.withUnsafeBytes { bytes in
                for face in 0..<6 {
                    cube.replace(region: MTLRegionMake2D(0, 0, size, size), mipmapLevel: level,
                                 slice: face, withBytes: bytes.baseAddress!, bytesPerRow: size * 8, bytesPerImage: size * size * 8)
                }
            }
        }
        let whiteImage = UIGraphicsImageRenderer(size: CGSize(width: 16, height: 16)).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 16, height: 16))
        }
        let faces = [UIImage](repeating: whiteImage, count: 6)
        let output = directory.appendingPathComponent("compare")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        for variant in ["global", "global-probe", "probe-only"] {
            let s = SCNScene()
            s.background.contents = UIColor(white: 0.1, alpha: 1)
            if variant != "probe-only" { s.lightingEnvironment.contents = faces }
            s.lightingEnvironment.intensity = 1
            let camera = SCNNode()
            camera.camera = SCNCamera()
            camera.camera?.wantsHDR = true
            camera.camera?.wantsExposureAdaptation = false
            camera.position = SCNVector3(0, 0, 5)
            s.rootNode.addChildNode(camera)
            for index in 0..<3 {
                let material = SCNMaterial()
                material.lightingModel = .physicallyBased
                material.diffuse.contents = UIColor(white: 0.5, alpha: 1)
                material.roughness.contents = Float(0.1)
                material.metalness.contents = Float(index) / 2
                let sphere = SCNSphere(radius: 0.5)
                sphere.segmentCount = 48
                sphere.firstMaterial = material
                let node = SCNNode(geometry: sphere)
                node.position.x = Float(index - 1) * 1.2
                s.rootNode.addChildNode(node)
            }
            if variant != "global" {
                let light = SCNLight()
                light.type = .probe
                light.probeType = .radiance
                light.probeUpdateType = .never
                light.probeExtents = SIMD3<Float>(repeating: 10)
                light.parallaxCorrectionEnabled = false
                try XCTUnwrap(light.probeEnvironment).contents = faces
                let probe = SCNNode()
                probe.light = light
                s.rootNode.addChildNode(probe)
            }
            let renderer = SCNRenderer(device: device, options: nil)
            renderer.scene = s
            renderer.pointOfView = camera
            renderer.autoenablesDefaultLighting = false
            var last: UIImage?
            for frame in 0..<8 {
                last = renderer.snapshot(atTime: Double(frame) / 60, with: CGSize(width: 720, height: 400), antialiasingMode: .multisampling4X)
            }
            try XCTUnwrap(last?.pngData()).write(to: output.appendingPathComponent(variant + ".png"))
        }
    }

    /// S125: distinguish a probe binding failure from table materials or HDR decoding.
    func testMinimalPreparedProbeBinding() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let descriptor = MTLTextureDescriptor.textureCubeDescriptor(pixelFormat: .rgba16Float, size: 16, mipmapped: true)
        descriptor.storageMode = .shared
        descriptor.usage = .shaderRead
        let cube = try XCTUnwrap(device.makeTexture(descriptor: descriptor))
        for level in 0..<cube.mipmapLevelCount {
            let size = max(1, 16 >> level)
            let pixels = [UInt16](repeating: Float16(1).bitPattern, count: size * size * 4)
            pixels.withUnsafeBytes { bytes in
                for face in 0..<6 {
                    cube.replace(region: MTLRegionMake2D(0, 0, size, size), mipmapLevel: level,
                                 slice: face, withBytes: bytes.baseAddress!, bytesPerRow: size * 8, bytesPerImage: size * size * 8)
                }
            }
        }
        let output = directory.appendingPathComponent("compare")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        for variant in ["global", "global-probe", "probe-only"] {
            let s = SCNScene()
            s.background.contents = UIColor(white: 0.1, alpha: 1)
            if variant != "probe-only" { s.lightingEnvironment.contents = try XCTUnwrap(MobileTableRendering.environmentURL) }
            s.lightingEnvironment.intensity = 1
            let camera = SCNNode()
            camera.camera = SCNCamera()
            camera.camera?.wantsHDR = true
            camera.camera?.wantsExposureAdaptation = false
            camera.position = SCNVector3(0, 0, 5)
            s.rootNode.addChildNode(camera)
            for index in 0..<3 {
                let material = SCNMaterial()
                material.lightingModel = .physicallyBased
                material.diffuse.contents = UIColor(white: 0.5, alpha: 1)
                material.roughness.contents = Float(0.1)
                material.metalness.contents = Float(index) / 2
                let sphere = SCNSphere(radius: 0.5)
                sphere.segmentCount = 48
                sphere.firstMaterial = material
                let node = SCNNode(geometry: sphere)
                node.position.x = Float(index - 1) * 1.2
                s.rootNode.addChildNode(node)
            }
            if variant != "global" {
                let light = SCNLight()
                light.type = .probe
                light.probeType = .radiance
                light.probeUpdateType = .never
                light.probeExtents = SIMD3<Float>(repeating: 10)
                light.parallaxCorrectionEnabled = false
                try XCTUnwrap(light.probeEnvironment).contents = cube
                let probe = SCNNode()
                probe.light = light
                s.rootNode.addChildNode(probe)
            }
            let renderer = SCNRenderer(device: device, options: nil)
            renderer.scene = s
            renderer.pointOfView = camera
            renderer.autoenablesDefaultLighting = false
            _ = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
                renderer.prepare([s]) { success in continuation.resume(returning: success) }
            }
            var last: UIImage?
            for frame in 0..<8 {
                try await Task.sleep(nanoseconds: 100_000_000)
                last = renderer.snapshot(atTime: Double(frame) / 60, with: CGSize(width: 720, height: 400), antialiasingMode: .multisampling4X)
            }
            try XCTUnwrap(last?.pngData()).write(to: output.appendingPathComponent(variant + ".png"))
        }
    }

    /// S126: distinguish a probe binding failure from table materials or HDR decoding.
    func testRealtimeProbeCapture() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let output = directory.appendingPathComponent("compare")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        for variant in ["global", "realtime"] {
            let s = SCNScene()
            s.background.contents = UIColor(white: 0.1, alpha: 1)
            s.lightingEnvironment.contents = try XCTUnwrap(MobileTableRendering.environmentURL)
            s.lightingEnvironment.intensity = 1
            let enclosure = SCNBox(width: 12, height: 12, length: 12, chamferRadius: 0)
            let wall = SCNMaterial()
            wall.lightingModel = .constant
            wall.diffuse.contents = UIColor.white
            wall.isDoubleSided = true
            enclosure.firstMaterial = wall
            s.rootNode.addChildNode(SCNNode(geometry: enclosure))
            let camera = SCNNode()
            camera.camera = SCNCamera()
            camera.camera?.wantsHDR = true
            camera.camera?.wantsExposureAdaptation = false
            camera.position = SCNVector3(0, 0, 5)
            s.rootNode.addChildNode(camera)
            for index in 0..<3 {
                let material = SCNMaterial()
                material.lightingModel = .physicallyBased
                material.diffuse.contents = UIColor(white: 0.5, alpha: 1)
                material.roughness.contents = Float(0.1)
                material.metalness.contents = Float(index) / 2
                let sphere = SCNSphere(radius: 0.5)
                sphere.segmentCount = 48
                sphere.firstMaterial = material
                let node = SCNNode(geometry: sphere)
                node.position.x = Float(index - 1) * 1.2
                s.rootNode.addChildNode(node)
            }
            if variant != "global" {
                let light = SCNLight()
                light.type = .probe
                light.probeType = .radiance
                light.probeUpdateType = .realtime
                light.probeExtents = SIMD3<Float>(repeating: 10)
                light.parallaxCorrectionEnabled = false
                let probe = SCNNode()
                probe.light = light
                probe.position = SCNVector3(0, 2, 0)
                s.rootNode.addChildNode(probe)
            }
            let renderer = SCNRenderer(device: device, options: nil)
            renderer.scene = s
            renderer.pointOfView = camera
            renderer.autoenablesDefaultLighting = false
            let prepared = await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
                renderer.prepare([s]) { success in continuation.resume(returning: success) }
            }
            XCTAssertTrue(prepared)
            var last: UIImage?
            for frame in 0..<8 {
                try await Task.sleep(nanoseconds: 100_000_000)
                last = renderer.snapshot(atTime: Double(frame) / 60, with: CGSize(width: 720, height: 400), antialiasingMode: .multisampling4X)
            }
            try XCTUnwrap(last?.pngData()).write(to: output.appendingPathComponent(variant + ".png"))
        }
    }

    /// S127: distinguish a probe binding failure from table materials or HDR decoding.
    func testViewRealtimeProbeCapture() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let output = directory.appendingPathComponent("compare")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        for variant in ["global", "realtime"] {
            let s = SCNScene()
            s.background.contents = UIColor(white: 0.1, alpha: 1)
            s.lightingEnvironment.contents = try XCTUnwrap(MobileTableRendering.environmentURL)
            s.lightingEnvironment.intensity = 1
            let enclosure = SCNBox(width: 12, height: 12, length: 12, chamferRadius: 0)
            let wall = SCNMaterial()
            wall.lightingModel = .constant
            wall.diffuse.contents = UIColor.white
            wall.isDoubleSided = true
            enclosure.firstMaterial = wall
            s.rootNode.addChildNode(SCNNode(geometry: enclosure))
            let camera = SCNNode()
            camera.camera = SCNCamera()
            camera.camera?.wantsHDR = true
            camera.camera?.wantsExposureAdaptation = false
            camera.position = SCNVector3(0, 0, 5)
            s.rootNode.addChildNode(camera)
            for index in 0..<3 {
                let material = SCNMaterial()
                material.lightingModel = .physicallyBased
                material.diffuse.contents = UIColor(white: 0.5, alpha: 1)
                material.roughness.contents = Float(0.1)
                material.metalness.contents = Float(index) / 2
                let sphere = SCNSphere(radius: 0.5)
                sphere.segmentCount = 48
                sphere.firstMaterial = material
                let node = SCNNode(geometry: sphere)
                node.position.x = Float(index - 1) * 1.2
                s.rootNode.addChildNode(node)
            }
            if variant != "global" {
                let light = SCNLight()
                light.type = .probe
                light.probeType = .radiance
                light.probeUpdateType = .realtime
                light.probeExtents = SIMD3<Float>(repeating: 10)
                light.parallaxCorrectionEnabled = false
                let probe = SCNNode()
                probe.light = light
                probe.position = SCNVector3(0, 2, 0)
                s.rootNode.addChildNode(probe)
            }
            let windowScene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
            let window = try XCTUnwrap(windowScene.windows.first { $0.isKeyWindow })
            let view = SCNView(frame: CGRect(x: 0, y: 0, width: 360, height: 200), options: [SCNView.Option.preferredRenderingAPI.rawValue: SCNRenderingAPI.metal.rawValue])
            view.scene = s
            view.pointOfView = camera
            view.autoenablesDefaultLighting = false
            view.antialiasingMode = .multisampling4X
            view.preferredFramesPerSecond = 60
            view.isPlaying = true
            view.rendersContinuously = true
            window.addSubview(view)
            defer { view.removeFromSuperview() }
            try await Task.sleep(nanoseconds: 1_000_000_000)
            let last: UIImage? = view.snapshot()
            try XCTUnwrap(last?.pngData()).write(to: output.appendingPathComponent(variant + ".png"))
        }
    }

    /// S129: artistic local-minus-distant reflection correction, not a replacement BRDF.
    func testBoxReflectionCorrection() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let cube = try diagnosticCubeTexture(name: "original")
        for variant in ["current", "identity", "local"] {
            let s = try scene(mobile: true)
            if variant != "current" {
                materials(s) { material in
                    let property = SCNMaterialProperty(contents: cube)
                    material.setValue(property, forKey: "localReflectionCube")
                    var modifiers = material.shaderModifiers ?? [:]
                    modifiers[.fragment] = """
                    #pragma arguments
                    texturecube<float> localReflectionCube;
                    #pragma body
                    float3 viewNormal = normalize(_surface.normal);
                    float3 toEye = normalize(-_surface.position);
                    float3 reflectedView = reflect(-toEye, viewNormal);
                    float3 direction = normalize((scn_frame.inverseViewTransform * float4(reflectedView, 0)).xyz);
                    float3 position = (scn_frame.inverseViewTransform * float4(_surface.position, 1)).xyz - float3(0, 1.8, 0);
                    float3 safeDirection = select(float3(-1e-6), float3(1e-6), direction >= 0.0);
                    safeDirection = select(safeDirection, direction, abs(direction) > 1e-6);
                    float3 face = select(float3(-3,-2,-2), float3(3,2,2), direction >= 0.0);
                    float3 distance = (face - position) / safeDirection;
                    float rayLength = min(distance.x, min(distance.y, distance.z));
                    float3 corrected = normalize(position + rayLength * direction);
                    constexpr sampler reflectionSampler(coord::normalized, filter::linear, mip_filter::linear);
                    float3 distantColor = localReflectionCube.sample(reflectionSampler, direction, level(1.0)).rgb;
                    float3 localColor = localReflectionCube.sample(reflectionSampler, \(variant == "identity" ? "direction" : "corrected"), level(1.0)).rgb;
                    float fresnel = 0.04 + 0.96 * pow(1.0 - saturate(dot(viewNormal, toEye)), 5.0);
                    _output.color.rgb = max(float3(0), _output.color.rgb + 0.7 * fresnel * (localColor - distantColor));
                    float ballPeak = max(_output.color.r, max(_output.color.g, _output.color.b));
                    _output.color.rgb /= 1.0 + 0.4 * max(0.0, ballPeak - 0.4);
                    """
                    material.shaderModifiers = modifiers
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(variant)-\(view)")
            }
        }
    }

    func testDielectricReflectionGain() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let cube = try diagnosticCubeTexture(name: "original")
        for variant in ["current", "identity", "gain1", "gain3"] {
            let s = try scene(mobile: true)
            if variant != "current" {
                materials(s) { material in
                    let property = SCNMaterialProperty(contents: cube)
                    material.setValue(property, forKey: "localReflectionCube")
                    var modifiers = material.shaderModifiers ?? [:]
                    modifiers[.fragment] = """
                    #pragma arguments
                    texturecube<float> localReflectionCube;
                    #pragma body
                    float3 viewNormal = normalize(_surface.normal);
                    float3 toEye = normalize(-_surface.position);
                    float3 reflectedView = reflect(-toEye, viewNormal);
                    float3 direction = normalize((scn_frame.inverseViewTransform * float4(reflectedView, 0)).xyz);
                    float3 position = (scn_frame.inverseViewTransform * float4(_surface.position, 1)).xyz - float3(0, 1.8, 0);
                    float3 safeDirection = select(float3(-1e-6), float3(1e-6), direction >= 0.0);
                    safeDirection = select(safeDirection, direction, abs(direction) > 1e-6);
                    float3 face = select(float3(-3,-2,-2), float3(3,2,2), direction >= 0.0);
                    float3 distance = (face - position) / safeDirection;
                    float rayLength = min(distance.x, min(distance.y, distance.z));
                    float3 corrected = normalize(position + rayLength * direction);
                    constexpr sampler reflectionSampler(coord::normalized, filter::linear, mip_filter::linear);
                    float3 distantColor = localReflectionCube.sample(reflectionSampler, direction, level(1.0)).rgb;
                    float3 localColor = localReflectionCube.sample(reflectionSampler, \(variant == "identity" ? "direction" : "corrected"), level(1.0)).rgb;
                    float fresnel = 0.04 + 0.96 * pow(1.0 - saturate(dot(viewNormal, toEye)), 5.0);
                    _output.color.rgb = max(float3(0), _output.color.rgb + 0.7 * \(variant == "identity" ? "0.0" : variant == "gain1" ? "1.0" : "3.0") * fresnel * distantColor);
                    float ballPeak = max(_output.color.r, max(_output.color.g, _output.color.b));
                    _output.color.rgb /= 1.0 + 0.4 * max(0.0, ballPeak - 0.4);
                    """
                    material.shaderModifiers = modifiers
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(variant)-\(view)")
            }
        }
    }

    func testNativeSceneArchiveRoundTrip() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let source = try scene(mobile: true)
        source.cameraNode.name = "v62ArchiveCamera"
        try capture(source, name: "original")
        let archive = SCNScene()
        archive.rootNode.addChildNode(source.rootNode.clone())
        archive.background.contents = source.background.contents
        archive.lightingEnvironment.contents = source.lightingEnvironment.contents
        archive.lightingEnvironment.intensity = source.lightingEnvironment.intensity
        // SCNKeyedArchiver cannot encode the NSValue matrix custom uniforms.
        // Keep their exact float values in a sidecar and restore before rendering.
        var contactUniforms: [String: [Float]] = [:]
        archive.rootNode.enumerateChildNodes { node, _ in
            for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                for group in 0..<4 {
                    let key = "contactGroup\(group)"
                    if let value = material.value(forKey: key) as? NSValue {
                        let m = simd_float4x4(value.scnMatrix4Value)
                        contactUniforms[key] = (0..<4).flatMap { c in (0..<4).map { r in m[c][r] } }
                        material.setValue(nil, forKey: key)
                    }
                }
            }
        }
        try JSONEncoder().encode(contactUniforms).write(to: directory.appendingPathComponent("contact-uniforms.json"))
        let url = directory.appendingPathComponent("candidate.scn")
        XCTAssertTrue(archive.write(to: url, options: nil, delegate: nil, progressHandler: nil))
        let restored = try SCNScene(url: url, options: nil)
        restored.rootNode.enumerateChildNodes { node, _ in
            for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                for (key, values) in contactUniforms {
                    var matrix = matrix_identity_float4x4
                    for c in 0..<4 { for r in 0..<4 { matrix[c][r] = values[c * 4 + r] } }
                    material.setValue(NSValue(scnMatrix4: SCNMatrix4(matrix)), forKey: key)
                }
            }
        }
        let camera = try XCTUnwrap(restored.rootNode.childNode(withName: "v62ArchiveCamera", recursively: true))
        XCTAssertEqual(camera.camera?.fieldOfView, source.cameraNode.camera?.fieldOfView)
        XCTAssertEqual(camera.camera?.exposureOffset, source.cameraNode.camera?.exposureOffset)
        for col in 0..<4 {
            for row in 0..<4 { XCTAssertEqual(camera.simdWorldTransform[col][row],source.cameraNode.simdWorldTransform[col][row],accuracy:1e-6) }
        }
        let renderer = SCNRenderer(device:try XCTUnwrap(MTLCreateSystemDefaultDevice()),options:nil)
        renderer.scene = restored
        renderer.pointOfView = camera
        renderer.autoenablesDefaultLighting = false
        _ = renderer.snapshot(atTime:0,with:CGSize(width:1176,height:2000),antialiasingMode:.multisampling4X)
        let image = renderer.snapshot(atTime:0,with:CGSize(width:1176,height:2000),antialiasingMode:.multisampling4X)
        try XCTUnwrap(image.pngData()).write(to:directory.appendingPathComponent("restored-ios.png"))
    }

    func testHDRDirectionConvention() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let output = directory
        try FileManager.default.createDirectory(at:output,withIntermediateDirectories:true)
        guard let device = MTLCreateSystemDefaultDevice() else { preconditionFailure("Metal device unavailable") }
        let descriptor = MTLTextureDescriptor.textureCubeDescriptor(pixelFormat: .rgba16Float, size: 16, mipmapped: true)
        descriptor.storageMode = .shared
        descriptor.usage = .shaderRead
        guard let cube = device.makeTexture(descriptor: descriptor) else { preconditionFailure("Cube allocation failed") }
        for level in 0..<cube.mipmapLevelCount {
            let size = max(1, 16 >> level)
            let pixels = [UInt16](repeating: Float16(1).bitPattern, count: size * size * 4)
            pixels.withUnsafeBytes { bytes in
                for face in 0..<6 {
                    cube.replace(region: MTLRegionMake2D(0,0,size,size), mipmapLevel: level, slice: face,
                                 withBytes: bytes.baseAddress!, bytesPerRow: size*8, bytesPerImage: size*size*8)
                }
            }
        }
        guard let redCube = device.makeTexture(descriptor: descriptor) else { preconditionFailure("Red cube allocation failed") }
        let faceColors: [[Float16]] = [[1,0,0,1],[0,1,0,1],[0,0,1,1],[1,1,0,1],[0,1,1,1],[1,0,1,1]]
        for level in 0..<redCube.mipmapLevelCount {
            let size = max(1,16 >> level)
            for face in 0..<6 {
                let pixels = Array(repeating: faceColors[face],count:size*size).flatMap { $0 }.map { $0.bitPattern }
                pixels.withUnsafeBytes { bytes in
                    redCube.replace(region: MTLRegionMake2D(0,0,size,size),mipmapLevel:level,slice:face,
                                    withBytes:bytes.baseAddress!,bytesPerRow:size*8,bytesPerImage:size*size*8)
                }
            }
        }
        for variant in ["global", "manual", "manual-flipZ"] {
            let scene = SCNScene()
            scene.background.contents = UIColor(white: 0.1, alpha: 1)
            scene.lightingEnvironment.contents = output.appendingPathComponent("direction.hdr")
            scene.lightingEnvironment.intensity = 1
            let camera = SCNNode()
            camera.camera = SCNCamera()
            camera.camera!.wantsHDR = true
            camera.camera!.wantsExposureAdaptation = false
            camera.position = SCNVector3(0,0,5)
            scene.rootNode.addChildNode(camera)
            for index in 0..<3 {
                let material = SCNMaterial()
                material.lightingModel = .physicallyBased
                material.diffuse.contents = UIColor(white:0.5,alpha:1)
                material.roughness.contents = Float(0.1)
                material.metalness.contents = Float(1)
                if variant != "global" {
                    material.setValue(SCNMaterialProperty(contents:redCube),forKey:"manualCube")
                    material.shaderModifiers = [.fragment: """
                    #pragma arguments
                    texturecube<float> manualCube;
                    #pragma body
                    float3 reflected = reflect(normalize(_surface.position), normalize(_surface.normal));
                    float3 direction = normalize((scn_frame.inverseViewTransform * float4(reflected,0)).xyz);
                    \(variant == "manual-flipZ" ? "direction.z = -direction.z;" : "")
                    constexpr sampler s(coord::normalized,filter::linear,mip_filter::linear);
                    _output.color.rgb = manualCube.sample(s,direction,level(0.0)).rgb;
                    """]
                }
                let sphere = SCNSphere(radius:0.5)
                sphere.segmentCount = 48
                sphere.firstMaterial = material
                let node = SCNNode(geometry:sphere)
                node.position.x = Float(index-1)*1.2
                scene.rootNode.addChildNode(node)
            }
            let renderer = SCNRenderer(device:device,options:nil)
            renderer.scene = scene
            renderer.pointOfView = camera
            renderer.autoenablesDefaultLighting = false
            var last: UIImage?
            for frame in 0..<8 {
                last = renderer.snapshot(atTime:Double(frame)/60,with:CGSize(width:720,height:400),antialiasingMode:.multisampling4X)
            }
            try XCTUnwrap(last?.pngData()).write(to:output.appendingPathComponent(variant+".png"))
        }
    }

    func testCurrentWoodVarnishLayers() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        for name in ["current", "substrate", "polished", "satin"] {
            let s = try scene(mobile: true)
            if name != "current" {
                var count = 0
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] where ["Wood", "BlackWood"].contains(material.name ?? "") {
                        material.roughness.contents = Float(0.45)
                        material.clearCoat.contents = Float(name == "substrate" ? 0 : 1)
                        material.clearCoatRoughness.contents = Float(name == "polished" ? 0.04 : 0.12)
                        count += 1
                    }
                }
                XCTAssertGreaterThan(count, 0)
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(name)-\(view)")
            }
        }
    }

    func testClothHueAtMatchedAlbedoLuminance() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        func decode(_ x: Double) -> Double { x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
        func encode(_ x: Double) -> Double { x <= 0.0031308 ? x * 12.92 : 1.055 * pow(x,1/2.4) - 0.055 }
        let weights = [0.2126, 0.7152, 0.0722]
        func luminance(_ a: [Double]) -> Double { zip(a,weights).map(*).reduce(0,+) }
        let base = [0.11,0.40,0.29].map(decode)
        let target = luminance(base)
        var records: [[String: Any]] = []
        for name in ["current", "green", "gray"] {
            var linear = name == "green" ? [0.11,0.40,0.12].map(decode) : name == "gray" ? [target,target,target] : base
            let scale = target / luminance(linear)
            linear = linear.map { $0 * scale }
            XCTAssertEqual(luminance(linear), target, accuracy: 1e-12)
            let rgb = linear.map(encode)
            records.append(["name":name,"linear":linear,"sRGB":rgb,"luminance":luminance(linear)])
            let s = try scene(mobile: true)
            var count = 0
            s.tableNode?.enumerateChildNodes { node, _ in
                for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                    m.diffuse.contents = UIColor(red: CGFloat(rgb[0]), green: CGFloat(rgb[1]), blue: CGFloat(rgb[2]), alpha: 1)
                    count += 1
                }
            }
            XCTAssertGreaterThan(count,0)
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(name)-\(view)")
            }
        }
        try JSONSerialization.data(withJSONObject: records, options: [.prettyPrinted, .sortedKeys])
            .write(to: directory.appendingPathComponent("albedo-colors.json"))
    }

    func testOffsetAreaGrayCalibration() throws { try offsetAreaEvidence(calibrated: false) }
    func testOffsetAreaMatchedAppearance() throws { try offsetAreaEvidence(calibrated: true) }

    private func offsetAreaEvidence(calibrated: Bool) throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        var variants: [(String, Double)] = [("current", 0)]
        if calibrated {
            let data = try Data(contentsOf: directory.appendingPathComponent("calibration.json"))
            let values = try JSONDecoder().decode([String: Double].self, from: data)
            variants += [("strip", try XCTUnwrap(values["strip"])), ("square", try XCTUnwrap(values["square"]))]
        } else {
            variants += [("strip", 10000), ("strip", 80000), ("square", 10000), ("square", 80000)]
        }
        for (name, intensity) in variants {
          for gray in (calibrated ? [true, false] : [true]) {
            let s = try scene(mobile: true)
            if name != "current" {
                var count = 0
                s.rootNode.enumerateChildNodes { node, _ in
                    guard let light = node.light, light.castsShadow else { return }
                    light.type = .area
                    light.areaType = .rectangle
                    light.areaExtents = name == "strip" ? SIMD3<Float>(2,0.4,0) : SIMD3<Float>(0.8,0.8,0)
                    light.drawsArea = true
                    light.doubleSided = true
                    light.attenuationEndDistance = 10
                    light.doubleSided = false
                    light.intensity = CGFloat(intensity)
                    XCTAssertEqual(node.position.x, 1, accuracy: 0.00001)
                    let target = SIMD3<Float>(0,s.surfaceY,0)
                    XCTAssertGreaterThan(simd_dot(node.simdWorldFront, simd_normalize(target-node.simdWorldPosition)), 0.9999)
                    count += 1
                }
                XCTAssertEqual(count, 1)
            }
            if gray {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                        m.diffuse.contents = UIColor(white: 0.5, alpha: 1)
                        m.multiply.contents = UIColor.white
                        m.normal.contents = nil
                        m.roughness.contents = Float(1)
                        var modifiers = m.shaderModifiers ?? [:]
                        modifiers.removeValue(forKey: .surface)
                        modifiers.removeValue(forKey: .fragment)
                        m.shaderModifiers = modifiers
                    }
                }
                try capture(s, name: "gray/\(name)-\(Int(intensity))")
            } else {
                for view in ["entry", "detail", "orbit"] {
                    if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                    if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                    for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                    try capture(s, name: "compare/\(name)-\(view)")
                }
            }
          }
        }
    }

    func testBallShadowResponseIsolation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        for variant in ["current", "no-shadow", "no-environment", "no-environment-no-shadow"] {
            let s = try scene(mobile: true)
            if variant.hasPrefix("no-environment") { s.lightingEnvironment.intensity = 0 }
            if variant.hasSuffix("no-shadow") {
                var changed = 0
                s.rootNode.enumerateChildNodes { node, _ in
                    guard let light = node.light, light.castsShadow else { return }
                    light.castsShadow = false
                    changed += 1
                }
                XCTAssertEqual(changed, 1)
            }
            for view in ["detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(variant)-\(view)")
            }
        }
    }

    func testCurrentBallNormalAndLightIsolation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        for variant in ["current", "radial", "no-key", "no-fill", "no-ambient", "no-environment"] {
            let s = try scene(mobile: true)
            if variant == "radial" {
                var changed = 0
                for ball in s.allBallNodes.values {
                    func configure(_ node: SCNNode) {
                        guard let geometry = node.geometry else { return }
                        let (lo, hi) = geometry.boundingBox
                        let center = (SIMD3<Float>(lo.x,lo.y,lo.z) + SIMD3<Float>(hi.x,hi.y,hi.z))/2
                        for material in geometry.materials {
                            var modifiers = material.shaderModifiers ?? [:]
                            modifiers[.geometry] = "#pragma body\n_geometry.normal = normalize(_geometry.position.xyz - float3(\(center.x),\(center.y),\(center.z)));"
                            material.shaderModifiers = modifiers
                            changed += 1
                        }
                    }
                    configure(ball)
                    ball.enumerateChildNodes { node, _ in configure(node) }
                }
                XCTAssertGreaterThan(changed, 0)
            }
            if variant == "no-environment" { s.lightingEnvironment.intensity = 0 }
            s.rootNode.enumerateChildNodes { node, _ in
                guard let light = node.light else { return }
                if variant == "no-key", light.castsShadow { light.intensity = 0 }
                if variant == "no-fill", light.type == .directional, !light.castsShadow { light.intensity = 0 }
                if variant == "no-ambient", light.type == .ambient { light.intensity = 0 }
            }
            for view in ["detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(variant)-\(view)")
            }
        }
    }

    func testBallAlbedoColorSpaceAudit() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        func linear(_ code: Double) -> Double {
            let x = code / 255
            return x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
        }
        let expected = [205.0, 29.0, 30.0].map(linear)
        for variant in ["texture", "linear", "raw"] {
            let s = try scene(mobile: true)
            let target = try XCTUnwrap(s.targetBallNodes.first)
            var count = 0
            func configure(_ node: SCNNode) {
                for material in node.geometry?.materials ?? [] {
                    let expression: String
                    if variant == "texture" { expression = "_surface.diffuse.rgb" }
                    else if variant == "linear" { expression = "float3(\(expected[0]), \(expected[1]), \(expected[2]))" }
                    else { expression = "float3(205.0/255.0, 29.0/255.0, 30.0/255.0)" }
                    material.shaderModifiers = [.fragment: "#pragma body\n_output.color.rgb = \(expression);"]
                    count += 1
                }
            }
            configure(target)
            target.enumerateChildNodes { node, _ in configure(node) }
            XCTAssertGreaterThan(count, 0)
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 90) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(variant)-\(view)")
            }
        }
        try JSONSerialization.data(withJSONObject: ["sourceRGB": [205,29,30], "expectedLinear": expected], options: [.prettyPrinted])
            .write(to: directory.appendingPathComponent("expected.json"))
    }

    func testBallDiffuseBindingIsolation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        var audit: [[String: String]] = []
        for variant in ["current", "neutralMultiply", "specularOnly"] {
            let s = try scene(mobile: true)
            let y = s.surfaceY + AngleSceneCalculator.ballRadius
            for (index, key) in s.allBallNodes.keys.sorted().enumerated() {
                s.showBall(key: key, scenePosition: SCNVector3(Float(index / 4) * 0.20 - 0.30, y, Float(index % 4) * 0.18 - 0.27))
                s.allBallNodes[key]?.simdOrientation = simd_quatf(angle: 0, axis: SIMD3<Float>(0,1,0))
            }
            s.setCueBallHomeOrientation(simd_quatf(angle: 0, axis: SIMD3<Float>(0,1,0)))
            materials(s) { material in
                if variant == "current" {
                    audit.append(["name": material.name ?? "", "diffuse": String(describing: material.diffuse.contents),
                                  "multiply": String(describing: material.multiply.contents),
                                  "ambient": String(describing: material.ambient.contents),
                                  "emission": String(describing: material.emission.contents),
                                  "roughness": String(describing: material.roughness.contents)])
                }
                if variant == "neutralMultiply" { material.multiply.contents = UIColor.white }
                if variant == "specularOnly" {
                    var modifiers = material.shaderModifiers ?? [:]
                    modifiers[.surface] = "#pragma body\n_surface.diffuse.rgb = float3(0.0);"
                    material.shaderModifiers = modifiers
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(variant)-\(view)")
            }
        }
        try JSONSerialization.data(withJSONObject: audit, options: [.prettyPrinted, .sortedKeys])
            .write(to: directory.appendingPathComponent("bindings.json"))
    }

    func testBoundedReflectionContent() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let cube = try diagnosticCubeTexture(name: "original")
        let photo = try diagnosticCubeTexture(name: "photo")
        for layout in ["pair", "palette"] {
        for variant in ["current", "half", "full"] {
            let s = try scene(mobile: true)
            if layout == "palette" {
                let y = s.surfaceY + AngleSceneCalculator.ballRadius
                for (index, key) in s.allBallNodes.keys.sorted().enumerated() {
                    s.showBall(key: key, scenePosition: SCNVector3(Float(index / 4) * 0.20 - 0.30, y, Float(index % 4) * 0.18 - 0.27))
                    s.allBallNodes[key]?.simdOrientation = simd_quatf(angle: 0, axis: SIMD3<Float>(0,1,0))
                }
                s.setCueBallHomeOrientation(simd_quatf(angle: 0, axis: SIMD3<Float>(0,1,0)))
            }
            if variant != "current" {
                materials(s) { material in
                    let property = SCNMaterialProperty(contents: cube)
                    material.setValue(property, forKey: "localReflectionCube")
                    material.setValue(SCNMaterialProperty(contents: photo), forKey: "photoReflectionCube")
                    var modifiers = material.shaderModifiers ?? [:]
                    modifiers[.fragment] = """
                    #pragma arguments
                    texturecube<float> localReflectionCube;
                    texturecube<float> photoReflectionCube;
                    #pragma body
                    float3 viewNormal = normalize(_surface.normal);
                    float3 toEye = normalize(-_surface.position);
                    float3 reflectedView = reflect(-toEye, viewNormal);
                    float3 direction = normalize((scn_frame.inverseViewTransform * float4(reflectedView, 0)).xyz);
                    constexpr sampler reflectionSampler(coord::normalized, filter::linear, mip_filter::linear);
                    float3 distantColor = localReflectionCube.sample(reflectionSampler, direction, level(1.0)).rgb;
                    float fresnel = 0.04 + 0.96 * pow(1.0 - saturate(dot(viewNormal, toEye)), 5.0);
                    float3 photoDirection = direction;
                    float3 photoColor = photoReflectionCube.sample(reflectionSampler, photoDirection, level(1.0)).rgb;
                    _output.color.rgb = max(float3(0), _output.color.rgb + \(variant == "half" ? "0.175" : "0.35") * fresnel * (photoColor - distantColor));
                    float ballPeak = max(_output.color.r, max(_output.color.g, _output.color.b));
                    _output.color.rgb /= 1.0 + 0.4 * max(0.0, ballPeak - 0.4);
                    """
                    material.shaderModifiers = modifiers
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(layout)/\(variant)-\(view)")
            }
        }
        }
    }

    func testReflectionContentDifference() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let cube = try diagnosticCubeTexture(name: "original")
        let photo = try diagnosticCubeTexture(name: "photo")
        for layout in ["pair", "palette"] {
        for variant in ["current", "photo", "photo90"] {
            let s = try scene(mobile: true)
            if layout == "palette" {
                let y = s.surfaceY + AngleSceneCalculator.ballRadius
                for (index, key) in s.allBallNodes.keys.sorted().enumerated() {
                    s.showBall(key: key, scenePosition: SCNVector3(Float(index / 4) * 0.20 - 0.30, y, Float(index % 4) * 0.18 - 0.27))
                    s.allBallNodes[key]?.simdOrientation = simd_quatf(angle: 0, axis: SIMD3<Float>(0,1,0))
                }
                s.setCueBallHomeOrientation(simd_quatf(angle: 0, axis: SIMD3<Float>(0,1,0)))
            }
            if variant != "current" {
                materials(s) { material in
                    let property = SCNMaterialProperty(contents: cube)
                    material.setValue(property, forKey: "localReflectionCube")
                    material.setValue(SCNMaterialProperty(contents: photo), forKey: "photoReflectionCube")
                    var modifiers = material.shaderModifiers ?? [:]
                    modifiers[.fragment] = """
                    #pragma arguments
                    texturecube<float> localReflectionCube;
                    texturecube<float> photoReflectionCube;
                    #pragma body
                    float3 viewNormal = normalize(_surface.normal);
                    float3 toEye = normalize(-_surface.position);
                    float3 reflectedView = reflect(-toEye, viewNormal);
                    float3 direction = normalize((scn_frame.inverseViewTransform * float4(reflectedView, 0)).xyz);
                    constexpr sampler reflectionSampler(coord::normalized, filter::linear, mip_filter::linear);
                    float3 distantColor = localReflectionCube.sample(reflectionSampler, direction, level(1.0)).rgb;
                    float fresnel = 0.04 + 0.96 * pow(1.0 - saturate(dot(viewNormal, toEye)), 5.0);
                    float3 photoDirection = \(variant == "photo90" ? "float3(-direction.z, direction.y, direction.x)" : "direction");
                    float3 photoColor = photoReflectionCube.sample(reflectionSampler, photoDirection, level(1.0)).rgb;
                    _output.color.rgb = max(float3(0), _output.color.rgb + 0.35 * fresnel * (photoColor - distantColor));
                    float ballPeak = max(_output.color.r, max(_output.color.g, _output.color.b));
                    _output.color.rgb /= 1.0 + 0.4 * max(0.0, ballPeak - 0.4);
                    """
                    material.shaderModifiers = modifiers
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(layout)/\(variant)-\(view)")
            }
        }
        }
    }

    func testOffsetKeyReflectionRestore() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let cube = try diagnosticCubeTexture(name: "original")
        for layout in ["pair", "palette"] {
        for variant in ["current", "restore", "boost"] {
            let s = try scene(mobile: true)
            if layout == "palette" {
                let y = s.surfaceY + AngleSceneCalculator.ballRadius
                for (index, key) in s.allBallNodes.keys.sorted().enumerated() {
                    s.showBall(key: key, scenePosition: SCNVector3(Float(index / 4) * 0.20 - 0.30, y, Float(index % 4) * 0.18 - 0.27))
                    s.allBallNodes[key]?.simdOrientation = simd_quatf(angle: 0, axis: SIMD3<Float>(0,1,0))
                }
                s.setCueBallHomeOrientation(simd_quatf(angle: 0, axis: SIMD3<Float>(0,1,0)))
            }
            if variant != "current" {
                materials(s) { material in
                    let property = SCNMaterialProperty(contents: cube)
                    material.setValue(property, forKey: "localReflectionCube")
                    var modifiers = material.shaderModifiers ?? [:]
                    modifiers[.fragment] = """
                    #pragma arguments
                    texturecube<float> localReflectionCube;
                    #pragma body
                    float3 viewNormal = normalize(_surface.normal);
                    float3 toEye = normalize(-_surface.position);
                    float3 reflectedView = reflect(-toEye, viewNormal);
                    float3 direction = normalize((scn_frame.inverseViewTransform * float4(reflectedView, 0)).xyz);
                    constexpr sampler reflectionSampler(coord::normalized, filter::linear, mip_filter::linear);
                    float3 distantColor = localReflectionCube.sample(reflectionSampler, direction, level(1.0)).rgb;
                    float fresnel = 0.04 + 0.96 * pow(1.0 - saturate(dot(viewNormal, toEye)), 5.0);
                    _output.color.rgb += \(variant == "restore" ? "0.35" : "0.7") * fresnel * distantColor;
                    float ballPeak = max(_output.color.r, max(_output.color.g, _output.color.b));
                    _output.color.rgb /= 1.0 + 0.4 * max(0.0, ballPeak - 0.4);
                    """
                    material.shaderModifiers = modifiers
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(layout)/\(variant)-\(view)")
            }
        }
        }
    }

    func testDirectionalDiffuseReflectionRestore() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let cube = try diagnosticCubeTexture(name: "original")
        for variant in ["current", "half", "halfRestored", "low", "lowRestored"] {
            let s = try scene(mobile: true)
            let environment = variant.hasPrefix("half") ? 0.35 : variant.hasPrefix("low") ? 0.1 : 0.7
            let key = variant.hasPrefix("half") ? 16.24344686890314 : variant.hasPrefix("low") ? 22.12959584327318 : 8.0
            s.lightingEnvironment.intensity = CGFloat(environment)
            s.rootNode.enumerateChildNodes { node, _ in
                if node.light?.castsShadow == true { node.light?.intensity = CGFloat(key) }
            }
            if variant.hasSuffix("Restored") {
                materials(s) { material in
                    let property = SCNMaterialProperty(contents: cube)
                    material.setValue(property, forKey: "localReflectionCube")
                    var modifiers = material.shaderModifiers ?? [:]
                    modifiers[.fragment] = """
                    #pragma arguments
                    texturecube<float> localReflectionCube;
                    #pragma body
                    float3 viewNormal = normalize(_surface.normal);
                    float3 toEye = normalize(-_surface.position);
                    float3 reflectedView = reflect(-toEye, viewNormal);
                    float3 direction = normalize((scn_frame.inverseViewTransform * float4(reflectedView, 0)).xyz);
                    constexpr sampler reflectionSampler(coord::normalized, filter::linear, mip_filter::linear);
                    float3 distantColor = localReflectionCube.sample(reflectionSampler, direction, level(1.0)).rgb;
                    float fresnel = 0.04 + 0.96 * pow(1.0 - saturate(dot(viewNormal, toEye)), 5.0);
                    _output.color.rgb += \(0.7 - environment) * fresnel * distantColor;
                    float ballPeak = max(_output.color.r, max(_output.color.g, _output.color.b));
                    _output.color.rgb /= 1.0 + 0.4 * max(0.0, ballPeak - 0.4);
                    """
                    material.shaderModifiers = modifiers
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(variant)-\(view)")
            }
        }
    }

    func testReflectionGainPalette() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let cube = try diagnosticCubeTexture(name: "original")
        for variant in ["current", "gain1", "gain3"] {
            let s = try scene(mobile: true)
            let y = s.surfaceY + AngleSceneCalculator.ballRadius
            for (index, key) in s.allBallNodes.keys.sorted().enumerated() {
                s.showBall(key: key, scenePosition: SCNVector3(Float(index / 4) * 0.20 - 0.30, y, Float(index % 4) * 0.18 - 0.27))
                s.allBallNodes[key]?.simdOrientation = simd_quatf(angle: 0, axis: SIMD3<Float>(0,1,0))
            }
            s.setCueBallHomeOrientation(simd_quatf(angle: 0, axis: SIMD3<Float>(0,1,0)))
            XCTAssertEqual(s.allBallNodes.values.filter { !$0.isHidden }.count, s.allBallNodes.count)
            if variant != "current" {
                materials(s) { material in
                    let property = SCNMaterialProperty(contents: cube)
                    material.setValue(property, forKey: "localReflectionCube")
                    var modifiers = material.shaderModifiers ?? [:]
                    modifiers[.fragment] = """
                    #pragma arguments
                    texturecube<float> localReflectionCube;
                    #pragma body
                    float3 viewNormal = normalize(_surface.normal);
                    float3 toEye = normalize(-_surface.position);
                    float3 reflectedView = reflect(-toEye, viewNormal);
                    float3 direction = normalize((scn_frame.inverseViewTransform * float4(reflectedView, 0)).xyz);
                    constexpr sampler reflectionSampler(coord::normalized, filter::linear, mip_filter::linear);
                    float3 distantColor = localReflectionCube.sample(reflectionSampler, direction, level(1.0)).rgb;
                    float fresnel = 0.04 + 0.96 * pow(1.0 - saturate(dot(viewNormal, toEye)), 5.0);
                    _output.color.rgb = max(float3(0), _output.color.rgb + 0.7 * \(variant == "identity" ? "0.0" : variant == "gain1" ? "1.0" : "3.0") * fresnel * distantColor);
                    float ballPeak = max(_output.color.r, max(_output.color.g, _output.color.b));
                    _output.color.rgb /= 1.0 + 0.4 * max(0.0, ballPeak - 0.4);
                    """
                    material.shaderModifiers = modifiers
                }
            }
            for angle in 0..<4 {
                if angle > 0 { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(variant)-angle\(angle)")
            }
        }
    }

    func testF0ReflectionDifference() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let cube = try diagnosticCubeTexture(name: "original")
        for variant in ["current", "f008", "f016", "f016NoCompensation"] {
            let s = try scene(mobile: true)
            if variant != "current" {
                materials(s) { material in
                    let property = SCNMaterialProperty(contents: cube)
                    material.setValue(property, forKey: "localReflectionCube")
                    var modifiers = material.shaderModifiers ?? [:]
                    let targetF0 = variant == "f008" ? 0.08 : 0.16
                    let diffuseScale = variant == "f016NoCompensation" ? 1.0 : (1.0 - targetF0) / 0.96
                    modifiers[.surface] = "#pragma body\n_surface.diffuse.rgb *= \(diffuseScale);"
                    modifiers[.fragment] = """
                    #pragma arguments
                    texturecube<float> localReflectionCube;
                    #pragma body
                    float3 viewNormal = normalize(_surface.normal);
                    float3 toEye = normalize(-_surface.position);
                    float3 reflectedView = reflect(-toEye, viewNormal);
                    float3 direction = normalize((scn_frame.inverseViewTransform * float4(reflectedView, 0)).xyz);
                    constexpr sampler reflectionSampler(coord::normalized, filter::linear, mip_filter::linear);
                    float3 distantColor = localReflectionCube.sample(reflectionSampler, direction, level(1.0)).rgb;
                    float fresnelDelta = \(targetF0 - 0.04) * (1.0 - pow(1.0 - saturate(dot(viewNormal, toEye)), 5.0));
                    _output.color.rgb += 0.7 * fresnelDelta * distantColor;
                    float ballPeak = max(_output.color.r, max(_output.color.g, _output.color.b));
                    _output.color.rgb /= 1.0 + 0.4 * max(0.0, ballPeak - 0.4);
                    """
                    material.shaderModifiers = modifiers
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(variant)-\(view)")
            }
        }
    }

    /// S131: scanned fleece luminance at its documented 0.3m width, no normal changes.
    func testScannedClothLuminance() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let texture = try XCTUnwrap(UIImage(contentsOfFile: directory.appendingPathComponent("Diffuse.jpg").path))
        for variant in ["current", "scan"] {
            let s = try scene(mobile: true)
            if variant == "scan" {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                        let property = SCNMaterialProperty(contents: texture)
                        property.wrapS = .repeat
                        property.wrapT = .repeat
                        material.setValue(property, forKey: "scannedCloth")
                        var modifiers = material.shaderModifiers ?? [:]
                        var surface = modifiers[.surface] ?? "#pragma body\n"
                        surface = surface.replacingOccurrences(of: "#pragma arguments", with: "#pragma arguments\ntexture2d<float> scannedCloth;")
                        surface = surface.replacingOccurrences(of: "_surface.diffuse.rgb *= clothFiber;", with: "")
                        surface += """

                        constexpr sampler clothSampler(coord::normalized, address::repeat, filter::linear, mip_filter::linear);
                        float2 clothUV = contactWorld.xz / 0.3;
                        float3 scannedColor = scannedCloth.sample(clothSampler, clothUV).rgb;
                        float scannedValue = dot(scannedColor, float3(0.2126,0.7152,0.0722)) / 0.2257850666;
                        _surface.diffuse.rgb *= scannedValue;
                        """
                        modifiers[.surface] = surface
                        material.shaderModifiers = modifiers
                    }
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(variant)-\(view)")
            }
        }
    }

    func testClothUVPhysicalScale() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let s = try scene(mobile: true)
        let bedY = try XCTUnwrap(MobileClothAlignment.measuredBedY(in: s))
        var groups: [[String: Any]] = []
        var nodes: [SCNNode] = []
        s.tableNode?.enumerateChildNodes { node, _ in
            if node.geometry?.materials.contains(where: { $0.name == "TaiNi" }) == true { nodes.append(node) }
        }
        for node in nodes {
            guard let geometry = node.geometry,
                  let positionIndex = geometry.sources.firstIndex(where: { $0.semantic == .vertex }),
                  let uvIndex = geometry.sources.firstIndex(where: { $0.semantic == .texcoord }) else { continue }
            let positions = geometry.sources[positionIndex], uv = geometry.sources[uvIndex]
            XCTAssertEqual(positions.bytesPerComponent, 4)
            XCTAssertEqual(uv.bytesPerComponent, 4)
            let positionChannel = geometry.geometrySourceChannels?[positionIndex].intValue ?? 0
            let uvChannel = geometry.geometrySourceChannels?[uvIndex].intValue ?? 0
            func value(_ source: SCNGeometrySource, _ index: Int, _ component: Int) -> Float {
                source.data.withUnsafeBytes { bytes in
                    bytes.loadUnaligned(fromByteOffset: source.dataOffset + index * source.dataStride + component * 4, as: Float.self)
                }
            }
            for (elementIndex, element) in geometry.elements.enumerated() where geometry.materials[elementIndex % geometry.materials.count].name == "TaiNi" {
                for (faceIndex, face) in try PocketLeatherMesh.decode(element).enumerated() {
                    var rows: [[Float]] = []
                    for offset in stride(from: 0, to: face.count, by: element.indicesChannelCount) {
                        let pi = Int(face[offset + positionChannel]), ti = Int(face[offset + uvChannel])
                        let local = SCNVector3(value(positions,pi,0),value(positions,pi,1),value(positions,pi,2))
                        let world = node.convertPosition(local, to: nil)
                        rows.append([world.x,world.y,world.z,value(uv,ti,0),value(uv,ti,1)])
                    }
                    if rows.allSatisfy({ abs($0[1] - bedY) < 0.00001 }) {
                        groups.append(["node":node.name ?? "", "face":faceIndex, "positionChannel":positionChannel, "uvChannel":uvChannel, "rows":rows])
                    }
                }
            }
        }
        XCTAssertFalse(groups.isEmpty)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: groups, options: [.prettyPrinted,.sortedKeys]).write(to: directory.appendingPathComponent("uv-world.json"))
    }

    func testScannedClothMaterial() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let diffuse = try XCTUnwrap(UIImage(contentsOfFile: directory.appendingPathComponent("Diffuse.jpg").path))
        let normal = try XCTUnwrap(UIImage(contentsOfFile: directory.appendingPathComponent("nor_gl.png").path))
        let roughness = try XCTUnwrap(UIImage(contentsOfFile: directory.appendingPathComponent("Rough.png").path))
        for variant in ["current", "scanned"] {
            let s = try scene(mobile: true)
            if variant == "scanned" {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                        material.diffuse.contents = diffuse
                        material.normal.contents = normal
                        material.normal.intensity = 1
                        material.roughness.contents = roughness
                        for property in [material.diffuse,material.normal,material.roughness] {
                            property.wrapS = .repeat
                            property.wrapT = .repeat
                            property.contentsTransform = SCNMatrix4MakeScale(1.4927868539218498, 1.4927868539218498, 1)
                        }
                        var modifiers = material.shaderModifiers ?? [:]
                        let surface = modifiers[.surface] ?? ""
                        modifiers[.surface] = surface.replacingOccurrences(of: "_surface.diffuse.rgb *= clothFiber;", with: "float scannedLuminance = dot(_surface.diffuse.rgb, float3(0.2126,0.7152,0.0722)) / 0.2257850666; _surface.diffuse.rgb = float3(0.011645430905844125,0.13286832155381798,0.06838485415816624) * scannedLuminance;")
                        material.shaderModifiers = modifiers
                    }
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(variant)-\(view)")
            }
        }
    }

    func testScannedNormalColorMetadata() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let diffuse = try XCTUnwrap(UIImage(contentsOfFile: directory.appendingPathComponent("Diffuse.jpg").path))
        let normal = try XCTUnwrap(UIImage(contentsOfFile: directory.appendingPathComponent("nor_gl.png").path))
        let roughness = try XCTUnwrap(UIImage(contentsOfFile: directory.appendingPathComponent("Rough.png").path))
        for variant in ["current", "tagged", "untagged-normal", "untagged-both"] {
            let s = try scene(mobile: true)
            if variant != "current" {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                        material.diffuse.contents = diffuse
                        material.normal.contents = variant == "tagged" ? normal : UIImage(contentsOfFile: directory.appendingPathComponent("untagged-nor_gl.png").path)
                        material.normal.intensity = 1
                        material.roughness.contents = variant == "untagged-both" ? UIImage(contentsOfFile: directory.appendingPathComponent("untagged-Rough.png").path) : roughness
                        for property in [material.diffuse,material.normal,material.roughness] {
                            property.wrapS = .repeat
                            property.wrapT = .repeat
                            property.contentsTransform = SCNMatrix4MakeScale(1.4927868539218498, 1.4927868539218498, 1)
                        }
                        var modifiers = material.shaderModifiers ?? [:]
                        let surface = modifiers[.surface] ?? ""
                        modifiers[.surface] = surface.replacingOccurrences(of: "_surface.diffuse.rgb *= clothFiber;", with: "float scannedLuminance = dot(_surface.diffuse.rgb, float3(0.2126,0.7152,0.0722)) / 0.2257850666; _surface.diffuse.rgb = float3(0.011645430905844125,0.13286832155381798,0.06838485415816624) * scannedLuminance;")
                        material.shaderModifiers = modifiers
                    }
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(variant)-\(view)")
            }
        }
    }

    func testScannedClothChannelIsolation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let diffuse = try XCTUnwrap(UIImage(contentsOfFile: directory.appendingPathComponent("Diffuse.jpg").path))
        let normal = try XCTUnwrap(UIImage(contentsOfFile: directory.appendingPathComponent("nor_gl.png").path))
        let roughness = try XCTUnwrap(UIImage(contentsOfFile: directory.appendingPathComponent("Rough.png").path))
        for variant in ["current", "diffuse", "normal", "roughness", "scanned"] {
            let s = try scene(mobile: true)
            if variant != "current" {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                        material.diffuse.contents = diffuse
                        var replaced = [material.diffuse]
                        if variant == "normal" || variant == "scanned" {
                            material.normal.contents = normal
                            material.normal.intensity = 1
                            replaced.append(material.normal)
                        }
                        if variant == "roughness" || variant == "scanned" {
                            material.roughness.contents = roughness
                            replaced.append(material.roughness)
                        }
                        for property in replaced {
                            property.wrapS = .repeat
                            property.wrapT = .repeat
                            property.contentsTransform = SCNMatrix4MakeScale(1.4927868539218498, 1.4927868539218498, 1)
                        }
                        var modifiers = material.shaderModifiers ?? [:]
                        let surface = modifiers[.surface] ?? ""
                        modifiers[.surface] = surface.replacingOccurrences(of: "_surface.diffuse.rgb *= clothFiber;", with: "float scannedLuminance = dot(_surface.diffuse.rgb, float3(0.2126,0.7152,0.0722)) / 0.2257850666; _surface.diffuse.rgb = float3(0.011645430905844125,0.13286832155381798,0.06838485415816624) * scannedLuminance;")
                        material.shaderModifiers = modifiers
                    }
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(variant)-\(view)")
            }
        }
    }

    /// S137 numeric diagnostic only: disable camera postprocessing to measure IBL.
    func testEnvironmentDiffuseNumericalCapture() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        for variant in ["full", "black", "normal", "calibration"] {
            let s = try scene(mobile: true)
            s.cameraNode.camera?.wantsHDR = false
            s.cameraNode.camera?.exposureOffset = 0
            s.rootNode.enumerateChildNodes { node, _ in node.light?.intensity = 0 }
            materials(s) { material in
                var modifiers = material.shaderModifiers ?? [:]
                modifiers[.surface] = "#pragma body\n_surface.diffuse.rgb = float3(\(variant == "black" ? "0.0" : "0.5"));"
                if variant == "normal" {
                    modifiers[.fragment] = "#pragma body\n_output.color.rgb = normalize((scn_frame.inverseViewTransform * float4(_surface.normal, 0)).xyz) * 0.5 + 0.5;"
                } else if variant == "calibration" {
                    modifiers[.fragment] = "#pragma body\n_output.color.rgb = float3(0.25);"
                } else {
                    modifiers[.fragment] = "#pragma body\n_output.color.rgb /= 4.0;"
                }
                material.shaderModifiers = modifiers
            }
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/\(variant)")
        }
    }

    func testExplicitCubeReflectionProbe() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        // World XZ horizontal, Y up, metres. The box describes a virtual
        // reflection volume only; scene geometry and the black background stay fixed.
        for name in ["current", "probe", "parallax", "narrow"] {
            let s = try scene(mobile: true)
            if name != "current" {
                let light = SCNLight()
                light.type = .probe
                light.probeType = .radiance
                light.probeUpdateType = .never
                light.probeExtents = SIMD3<Float>(6, 4, 4)
                light.probeOffset = .zero
                light.parallaxCorrectionEnabled = name != "probe"
                light.parallaxExtentsFactor = SIMD3<Float>(repeating: 1)
                let property = try XCTUnwrap(light.probeEnvironment)
                property.contents = try diagnosticCubeTexture(name: name == "narrow" ? "narrow" : "original")
                property.intensity = 0.7
                let node = SCNNode()
                node.name = "S108StaticReflectionProbe"
                node.light = light
                node.position = SCNVector3(0, s.surfaceY + 1.0, 0)
                s.rootNode.addChildNode(node)
                XCTAssertEqual(light.probeUpdateType, .never)
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testStaticLocalReflectionProbe() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        // World XZ horizontal, Y up, metres. The box describes a virtual
        // reflection volume only; scene geometry and the black background stay fixed.
        for name in ["current", "probe", "parallax", "narrow"] {
            let s = try scene(mobile: true)
            if name != "current" {
                let light = SCNLight()
                light.type = .probe
                light.probeType = .radiance
                light.probeUpdateType = .never
                light.probeExtents = SIMD3<Float>(6, 4, 4)
                light.probeOffset = .zero
                light.parallaxCorrectionEnabled = name != "probe"
                light.parallaxExtentsFactor = SIMD3<Float>(repeating: 1)
                let property = try XCTUnwrap(light.probeEnvironment)
                property.contents = name == "narrow" ? directory.appendingPathComponent("narrow.hdr") : try XCTUnwrap(MobileTableRendering.environmentURL)
                property.intensity = 0.7
                let node = SCNNode()
                node.name = "S108StaticReflectionProbe"
                node.light = light
                node.position = SCNVector3(0, s.surfaceY + 1.0, 0)
                s.rootNode.addChildNode(node)
                XCTAssertEqual(light.probeUpdateType, .never)
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testFiniteAreaKeyIntensityRange() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        // Preserve the existing key's position and downward -Z orientation.
        // World XZ horizontal / Y up / metres. Shape is invisible to the camera.
        for (name, intensity) in [("current", 8.0), ("area800", 800.0), ("area2400", 2400.0), ("area8000", 8000.0)] {
            let s = try scene(mobile: true)
            if name != "current" {
                s.rootNode.enumerateChildNodes { node, _ in
                    guard let light = node.light, light.castsShadow else { return }
                    light.type = .area
                    light.areaType = .rectangle
                    light.areaExtents = SIMD3<Float>(2, 0.4, 0)
                    light.drawsArea = true
                    light.doubleSided = true
                    light.attenuationEndDistance = 10
                    light.doubleSided = false
                    light.intensity = CGFloat(intensity)
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testAreaSourcePlainMaterialIsolation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (name, type) in [("off", SCNLight.LightType.area), ("area", .area), ("spot", .spot), ("omni", .omni)] {
            let s = try scene(mobile: true)
            s.lightingEnvironment.contents = nil
            s.lightingEnvironment.intensity = 0
            s.rootNode.enumerateChildNodes { node, _ in
                if let light = node.light {
                    if light.castsShadow {
                        light.castsShadow = false
                        light.type = type
                        light.intensity = name == "off" ? 0 : 2000
                        light.areaType = .rectangle
                        light.areaExtents = SIMD3<Float>(2, 0.4, 1)
                        light.drawsArea = true
                    light.doubleSided = true
                    light.attenuationEndDistance = 10
                        light.doubleSided = true
                    } else { light.intensity = 0 }
                }
                for material in node.geometry?.materials ?? [] {
                    material.shaderModifiers = nil
                    material.lightingModel = .physicallyBased
                    material.diffuse.contents = UIColor(white: 0.5, alpha: 1)
                    material.multiply.contents = UIColor.white
                    material.normal.contents = nil
                    material.roughness.contents = Float(0.3)
                    material.metalness.contents = Float(0)
                    material.emission.contents = UIColor.black
                    material.ambientOcclusion.contents = UIColor.white
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testAreaSourceShadowIsolation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        // Preserve the existing key's position and downward -Z orientation.
        // World XZ horizontal / Y up / metres. Shape is invisible to the camera.
        for (name, intensity) in [("current", 8.0), ("shadowed", 8000.0), ("unshadowed", 8000.0), ("two-sided", 8000.0)] {
            let s = try scene(mobile: true)
            if name != "current" {
                s.rootNode.enumerateChildNodes { node, _ in
                    guard let light = node.light, light.castsShadow else { return }
                    light.type = .area
                    light.areaType = .rectangle
                    light.areaExtents = SIMD3<Float>(2, 0.4, 0)
                    light.drawsArea = true
                    light.doubleSided = true
                    light.attenuationEndDistance = 10
                    light.doubleSided = name == "two-sided"
                    light.castsShadow = name == "shadowed"
                    light.intensity = CGFloat(intensity)
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testAreaSourceCalibratedRange() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        // Preserve the existing key's position and downward -Z orientation.
        // World XZ horizontal / Y up / metres. Shape is invisible to the camera.
        for (name, intensity) in [("current", 8.0), ("area30000", 30000.0), ("area100000", 100000.0), ("area300000", 300000.0)] {
            let s = try scene(mobile: true)
            if name != "current" {
                s.rootNode.enumerateChildNodes { node, _ in
                    guard let light = node.light, light.castsShadow else { return }
                    light.type = .area
                    light.areaType = .rectangle
                    light.areaExtents = SIMD3<Float>(2, 0.4, 0)
                    light.drawsArea = true
                    light.doubleSided = true
                    light.attenuationEndDistance = 10
                    light.doubleSided = false
                    light.intensity = CGFloat(intensity)
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testBrightnessMatchedAreaSource() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        // Preserve the existing key's position and downward -Z orientation.
        // World XZ horizontal / Y up / metres. Shape is invisible to the camera.
        for (name, intensity) in [("current", 8.0), ("area10000", 10000.0), ("cross10000", 10000.0)] {
            let s = try scene(mobile: true)
            if name != "current" {
                s.rootNode.enumerateChildNodes { node, _ in
                    guard let light = node.light, light.castsShadow else { return }
                    light.type = .area
                    light.areaType = .rectangle
                    light.areaExtents = name == "cross10000" ? SIMD3<Float>(0.4, 2, 0) : SIMD3<Float>(2, 0.4, 0)
                    light.drawsArea = true
                    light.doubleSided = true
                    light.attenuationEndDistance = 10
                    light.doubleSided = false
                    light.intensity = CGFloat(intensity)
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testFiniteAreaKeySource() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        // Preserve the existing key's position and downward -Z orientation.
        // World XZ horizontal / Y up / metres. Shape is invisible to the camera.
        for (name, intensity) in [("current", 8.0), ("area8", 8.0), ("area24", 24.0), ("area80", 80.0)] {
            let s = try scene(mobile: true)
            if name != "current" {
                s.rootNode.enumerateChildNodes { node, _ in
                    guard let light = node.light, light.castsShadow else { return }
                    light.type = .area
                    light.areaType = .rectangle
                    light.areaExtents = SIMD3<Float>(2, 0.4, 0)
                    light.drawsArea = true
                    light.doubleSided = true
                    light.attenuationEndDistance = 10
                    light.doubleSided = false
                    light.intensity = CGFloat(intensity)
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testOrientedScannedRailAlbedo() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let texture = try XCTUnwrap(UIImage(contentsOfFile: directory.appendingPathComponent("wood-rotated.png").path))
        XCTAssertEqual(texture.cgImage?.width, 1024)
        XCTAssertEqual(texture.cgImage?.height, 1024)
        for name in ["current", "scan", "matched"] {
            let s = try scene(mobile: true)
            if name != "current" {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] where material.name == "BlackWood" {
                        material.diffuse.contents = texture
                        var modifiers = material.shaderModifiers ?? [:]
                        modifiers[.surface] = name == "matched" ? """
                        #pragma body
                        _surface.diffuse.rgb *= float3(0.796942509,1.658398317,2.352739275);
                        """ : "#pragma body\n"
                        material.shaderModifiers = modifiers
                    }
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testScannedRailAlbedo() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let texture = try XCTUnwrap(UIImage(contentsOfFile: directory.appendingPathComponent("wood.jpg").path))
        XCTAssertEqual(texture.cgImage?.width, 1024)
        XCTAssertEqual(texture.cgImage?.height, 1024)
        for name in ["current", "scan", "matched"] {
            let s = try scene(mobile: true)
            if name != "current" {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] where material.name == "BlackWood" {
                        material.diffuse.contents = texture
                        var modifiers = material.shaderModifiers ?? [:]
                        modifiers[.surface] = name == "matched" ? """
                        #pragma body
                        _surface.diffuse.rgb *= float3(0.796942509,1.658398317,2.352739275);
                        """ : "#pragma body\n"
                        material.shaderModifiers = modifiers
                    }
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testWoodAlbedoSuppression() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (name, blend) in [("current", 0.0), ("half", 0.5), ("original-albedo", 1.0)] {
            let s = try scene(mobile: true)
            s.tableNode?.enumerateChildNodes { node, _ in
                for material in node.geometry?.materials ?? [] where ["Wood", "BlackWood"].contains(material.name ?? "") {
                    // Both candidate wood materials already share the smoother Wood
                    // texture. Vary only the albedo suppression, not UVs or normals.
                    let oldExpression = material.name == "BlackWood"
                        ? "_surface.diffuse.rgb * float3(0.35407753,0.41952911,0.38761742)"
                        : "mix(float3(0.045,0.023,0.012), _surface.diffuse.rgb, 0.5)"
                    var modifiers = material.shaderModifiers ?? [:]
                    modifiers[.surface] = """
                    #pragma body
                    _surface.diffuse.rgb = mix(\(oldExpression), _surface.diffuse.rgb, \(blend));
                    """
                    material.shaderModifiers = modifiers
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testNarrowEnvironmentRailResponse() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (name, roughness) in [("current", 0.24), ("narrow", 0.24), ("polished", 0.12), ("satin", 0.38)] {
            let s = try scene(mobile: true)
            if name != "current" {
                let url = directory.appendingPathComponent("narrow.hdr")
                XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
                s.lightingEnvironment.contents = url
            }
            s.tableNode?.enumerateChildNodes { node, _ in
                for material in node.geometry?.materials ?? [] where ["Wood", "BlackWood"].contains(material.name ?? "") {
                    material.roughness.contents = Float(roughness)
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testPhotographicStudioEnvironment() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for name in ["current", "studio", "studio90"] {
            let s = try scene(mobile: true)
            if name != "current" {
                let url = directory.appendingPathComponent("\(name).hdr")
                XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
                s.lightingEnvironment.contents = url
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testBilliardHallEnvironment() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for name in ["current", "hall", "hall90"] {
            let s = try scene(mobile: true)
            if name != "current" {
                let url = directory.appendingPathComponent("\(name).hdr")
                XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
                s.lightingEnvironment.contents = url
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testWarmBarEnvironment() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for name in ["current", "bar", "bar90"] {
            let s = try scene(mobile: true)
            if name != "current" {
                let url = directory.appendingPathComponent("\(name).hdr")
                XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
                s.lightingEnvironment.contents = url
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testNeutralBarEnvironment() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for name in ["current", "bar", "bar90"] {
            let s = try scene(mobile: true)
            if name != "current" {
                let url = directory.appendingPathComponent("\(name).hdr")
                XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
                s.lightingEnvironment.contents = url
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testBallSpecularResponseControl() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        // Diagnostic: establish whether SceneKit PBR exposes dielectric response
        // through the surface specular field before designing a production change.
        for (name, strength) in [("current", -1.0), ("zero", 0.0), ("double", 2.0), ("quad", 4.0)] {
            let s = try scene(mobile: true)
            if strength >= 0 {
                materials(s) { material in
                    var modifiers = material.shaderModifiers ?? [:]
                    modifiers[.surface] = "#pragma body\n_surface.specular.rgb *= \(strength);"
                    material.shaderModifiers = modifiers
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testMomentMatchedEnvironment() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for name in ["current", "matched", "matched90"] {
            let s = try scene(mobile: true)
            if name != "current" {
                let url = directory.appendingPathComponent("\(name).hdr")
                XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
                s.lightingEnvironment.contents = url
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testAchromaticBarEnvironment() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for name in ["current", "bar", "bar90"] {
            let s = try scene(mobile: true)
            if name != "current" {
                let url = directory.appendingPathComponent("\(name).hdr")
                XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
                s.lightingEnvironment.contents = url
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testRowMatchedStudioEnvironment() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for name in ["current", "matched", "matched90"] {
            let s = try scene(mobile: true)
            if name != "current" {
                let url = directory.appendingPathComponent("\(name).hdr")
                XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
                s.lightingEnvironment.contents = url
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testLowAngleEnvironmentPanels() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for name in ["current", "low3", "low8"] {
            let s = try scene(mobile: true)
            if name != "current" {
                let url = directory.appendingPathComponent("\(name).hdr")
                XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
                s.lightingEnvironment.contents = url
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testStructuredEnvironment() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for name in ["current", "walls4", "walls8"] {
            let s = try scene(mobile: true)
            if name != "current" {
                let url = directory.appendingPathComponent("\(name).hdr")
                XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
                s.lightingEnvironment.contents = url
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testUpperRailFinish() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (name, roughness) in [("current", 0.24), ("polished", 0.12), ("satin", 0.38)] {
            let s = try scene(mobile: true)
            s.tableNode?.enumerateChildNodes { node, _ in
                for material in node.geometry?.materials ?? [] where material.name == "BlackWood" {
                    material.roughness.contents = Float(roughness)
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testRailNormalAudit() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let s = try scene(mobile: true)
        var rows: [[String: Any]] = []
        s.tableNode?.enumerateChildNodes { node, _ in
            guard let g = node.geometry,
                  let positions = g.sources(for: .vertex).first,
                  let normals = g.sources(for: .normal).first,
                  positions.bytesPerComponent == 4, normals.bytesPerComponent == 4,
                  positions.usesFloatComponents, normals.usesFloatComponents else { return }
            let pc = g.geometrySourceChannels?[g.sources.firstIndex(of: positions) ?? 0].intValue ?? 0
            let nc = g.geometrySourceChannels?[g.sources.firstIndex(of: normals) ?? 0].intValue ?? 0
            let normalMatrix = simd_transpose(simd_inverse(node.simdWorldTransform))
            func read(_ source: SCNGeometrySource, _ index: Int) -> SIMD3<Float> {
                source.data.withUnsafeBytes { bytes in
                    let offset = source.dataOffset + index * source.dataStride
                    return SIMD3(bytes.loadUnaligned(fromByteOffset: offset, as: Float.self),
                                 bytes.loadUnaligned(fromByteOffset: offset+4, as: Float.self),
                                 bytes.loadUnaligned(fromByteOffset: offset+8, as: Float.self))
                }
            }
            for (index, element) in g.elements.enumerated() {
                guard !g.materials.isEmpty else { continue }
                let name = g.materials[index % g.materials.count].name ?? ""
                guard ["Wood", "BlackWood"].contains(name) else { continue }
                do {
                    for face in try PocketLeatherMesh.decode(element) {
                        var points: [[Float]] = [], directions: [[Float]] = []
                        for offset in stride(from: 0, to: face.count, by: element.indicesChannelCount) {
                            let p = read(positions, Int(face[offset+pc]))
                            let world = node.simdWorldTransform * SIMD4(p.x,p.y,p.z,1)
                            let n = read(normals, Int(face[offset+nc]))
                            let transformed = normalMatrix * SIMD4(n.x,n.y,n.z,0)
                            let unit = simd_normalize(SIMD3(transformed.x,transformed.y,transformed.z))
                            points.append([world.x,world.y,world.z]); directions.append([unit.x,unit.y,unit.z])
                        }
                        if points.contains(where: { $0[1] > 0.78 }) {
                            rows.append(["material":name,"points":points,"normals":directions])
                        }
                    }
                } catch { XCTFail("Rail mesh decode failed: \(error)") }
            }
        }
        XCTAssertFalse(rows.isEmpty)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: rows).write(to: directory.appendingPathComponent("rail-faces.json"))
        try capture(s, name: "current")
    }

    func testNativeBallCoatPalette() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (name, coat) in [("current", 0.0), ("coat50", 0.5)] {
            let s = try scene(mobile: true)
            let y = s.surfaceY + AngleSceneCalculator.ballRadius
            for (index, key) in s.allBallNodes.keys.sorted().enumerated() {
                s.showBall(key: key, scenePosition: SCNVector3(Float(index / 4) * 0.20 - 0.30, y, Float(index % 4) * 0.18 - 0.27))
            }
            materials(s) { material in
                material.clearCoat.contents = Float(coat)
                material.clearCoatRoughness.contents = Float(0.04)
            }
            for angle in 0..<4 {
                if angle > 0 { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-angle\(angle)")
            }
        }
    }

    func testNativeBallCoat() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (name, coat) in [("current", 0.0), ("coat50", 0.5), ("coat100", 1.0)] {
            let s = try scene(mobile: true)
            materials(s) { material in
                print("BALL_COAT", name, String(describing: material.clearCoat.contents), String(describing: material.clearCoatRoughness.contents))
                if coat > 0 {
                    material.clearCoat.contents = Float(coat)
                    material.clearCoatRoughness.contents = Float(0.04)
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testCurrentHighlightCompressionAblation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (name, strength) in [("s95", 0.4), ("uncompressed", 0.0)] {
            let s = try scene(mobile: true)
            materials(s) { material in
                var modifiers = material.shaderModifiers ?? [:]
                modifiers[.fragment] = """
                #pragma body
                float ballPeak = max(_output.color.r, max(_output.color.g, _output.color.b));
                _output.color.rgb /= 1.0 + \(strength) * max(0.0, ballPeak - 0.4);
                """
                material.shaderModifiers = modifiers
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testBallHighlightShoulder() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (name, strength) in [("current", 0.0), ("soft40", 0.4), ("soft80", 0.8)] {
            let s = try scene(mobile: true)
            materials(s) { material in
                var modifiers = material.shaderModifiers ?? [:]
                modifiers[.fragment] = """
                #pragma body
                float ballPeak = max(_output.color.r, max(_output.color.g, _output.color.b));
                _output.color.rgb /= 1.0 + \(strength) * max(0.0, ballPeak - 0.4);
                """
                material.shaderModifiers = modifiers
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testBallShoulderPalette() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (name, strength) in [("current", 0.0), ("soft40", 0.4)] {
            let s = try scene(mobile: true)
            let y = s.surfaceY + AngleSceneCalculator.ballRadius
            for (index, key) in s.allBallNodes.keys.sorted().enumerated() {
                s.showBall(key: key, scenePosition: SCNVector3(Float(index / 4) * 0.20 - 0.30, y, Float(index % 4) * 0.18 - 0.27))
            }
            materials(s) { material in
                var modifiers = material.shaderModifiers ?? [:]
                modifiers[.fragment] = """
                #pragma body
                float ballPeak = max(_output.color.r, max(_output.color.g, _output.color.b));
                _output.color.rgb /= 1.0 + \(strength) * max(0.0, ballPeak - 0.4);
                """
                material.shaderModifiers = modifiers
            }
            for angle in 0..<4 {
                if angle > 0 { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-angle\(angle)")
            }
        }
    }

    func testBallLinearBaseColorAblation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit diagnostic run")
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let queue = try XCTUnwrap(device.makeCommandQueue())
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        func raw(_ scene: SCNScene, camera: SCNNode, name: String, width: Int = 1176, height: Int = 2000) throws -> [UInt16] {
            let renderer = SCNRenderer(device: device, options: nil)
            renderer.scene = scene; renderer.pointOfView = camera; renderer.autoenablesDefaultLighting = false
            if let training = scene as? AngleTrainingScene { renderer.delegate = training.contactOcclusion }
            let cd = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: width, height: height, mipmapped: false)
            cd.usage = [.renderTarget, .shaderRead]; cd.storageMode = .shared
            let color = try XCTUnwrap(device.makeTexture(descriptor: cd))
            let dd = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float, width: width, height: height, mipmapped: false)
            dd.usage = .renderTarget; dd.storageMode = .private
            let depth = try XCTUnwrap(device.makeTexture(descriptor: dd))
            for _ in 0..<2 {
                let pass = MTLRenderPassDescriptor()
                pass.colorAttachments[0].texture = color
                pass.colorAttachments[0].loadAction = .clear; pass.colorAttachments[0].storeAction = .store
                pass.depthAttachment.texture = depth; pass.depthAttachment.loadAction = .clear
                pass.depthAttachment.storeAction = .dontCare; pass.depthAttachment.clearDepth = 1
                let command = try XCTUnwrap(queue.makeCommandBuffer())
                renderer.render(atTime: 0, viewport: CGRect(x: 0,y: 0,width: width,height: height), commandBuffer: command, passDescriptor: pass)
                command.commit(); command.waitUntilCompleted()
                XCTAssertEqual(command.status, .completed, String(describing: command.error))
            }
            var values = [UInt16](repeating: 0, count: width*height*4)
            values.withUnsafeMutableBytes { color.getBytes($0.baseAddress!, bytesPerRow: width*8, from: MTLRegionMake2D(0,0,width,height), mipmapLevel: 0) }
            if name == "entry" {
                XCTAssertTrue(values.allSatisfy { Float16(bitPattern: $0).isFinite }, "Current scene must not emit non-finite linear HDR pixels")
            }
            try values.withUnsafeBytes { Data($0) }.write(to: directory.appendingPathComponent(name + ".rgba16f"))
            return values
        }

        for variant in ["current", "uncompressed", "zeroBase"] {
            let s = try scene(mobile: true)
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            if variant != "current" {
                materials(s) { m in
                    var modifiers = m.shaderModifiers ?? [:]
                    modifiers.removeValue(forKey: .fragment)
                    if variant == "zeroBase" {
                        modifiers[.surface] = "#pragma body\n_surface.diffuse.rgb = float3(0);"
                    }
                    m.shaderModifiers = modifiers
                }
            }
            try capture(s, name: variant)
            _ = try raw(s, camera: s.cameraNode, name: variant)
        }
    }

    func testBallBaseResponseFit() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        for variant in ["current", "baseFit"] {
            let s = try scene(mobile: true)
            if variant == "baseFit" {
                materials(s) { m in
                    var modifiers = m.shaderModifiers ?? [:]
                    modifiers.removeValue(forKey: .fragment)
                    modifiers[.surface] = "#pragma body\n_surface.diffuse.rgb *= 0.7587012229247322;"
                    m.shaderModifiers = modifiers
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(variant)-\(view)")
            }
        }
    }

    func testReferencePresentedFrames() async throws {
        try await captureReferencePresentedFrames(requestedFPS: 60)
    }

    func testReferencePresentedFrames120() async throws {
        try await captureReferencePresentedFrames(requestedFPS: 120)
    }

    func testReferenceCostWithoutBallShading() async throws {
        try await captureReferencePresentedFrames(requestedFPS: 120, component: "without-ball-shading")
    }

    func testReferenceCostWithoutClothShading() async throws {
        try await captureReferencePresentedFrames(requestedFPS: 120, component: "without-cloth-shading")
    }

    func testReferencePresentedFrames120Precomputed() async throws {
        try await captureReferencePresentedFrames(requestedFPS: 120, component: "precomputed-balls")
    }

    func testReferencePresentedFrames120AA2() async throws {
        try await captureReferencePresentedFrames(requestedFPS: 120, component: "aa2")
    }

    func testReferenceMixed120() async throws {
        try await captureReferencePresentedFrames(requestedFPS: 120, component: "mixed", duration: 120)
    }

    func testReferenceSustained120() async throws {
        try await captureReferencePresentedFrames(requestedFPS: 120, duration: 60)
    }

    private func captureReferencePresentedFrames(requestedFPS: Int, component: String = "full", duration: Double? = nil) async throws {
        #if targetEnvironment(simulator)
        throw XCTSkip("Physical-device presentation probe only")
        #else
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil,"Explicit device probe")
        try XCTSkipUnless(ProcessInfo.processInfo.thermalState == .nominal, "Cool device required before presentation probe")
        let device=try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let window=try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow))
        let s=try scene(mobile:true);MobileReferenceLighting.apply(to:s)
        for (i,key) in s.allBallNodes.keys.sorted().enumerated() {
            guard let node=s.allBallNodes[key] else { continue }
            node.isHidden=false;node.opacity=1
            node.position=SCNVector3(-0.6+Float(i/4)*0.4,s.surfaceY+AngleSceneCalculator.ballRadius,-0.3+Float(i%4)*0.2)
        }
        if component == "precomputed-balls" { precomputeBallSamples(s) }
        if component == "without-ball-shading" {
            materials(s) { m in m.shaderModifiers = nil; m.lightingModel = .constant }
        }
        if component == "without-cloth-shading" {
            s.tableNode?.enumerateChildNodes { node, _ in
                for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                    m.shaderModifiers = nil; m.lightingModel = .constant
                }
            }
        }
        let view=MTKView(frame:window.bounds,device:device)
        view.colorPixelFormat = .bgra8Unorm_srgb;view.depthStencilPixelFormat = .depth32Float_stencil8
        view.sampleCount=component == "aa2" ? 2 : 4;view.framebufferOnly=false;view.preferredFramesPerSecond=min(requestedFPS, window.screen.maximumFramesPerSecond)
        let probe=ReferenceFrameProbe(scene:s,device:device);probe.mixedActivity = component == "mixed";view.delegate=probe
        window.addSubview(view)
        defer { view.isPaused=true;view.delegate=nil;view.removeFromSuperview() }
        let thermalStart=ProcessInfo.processInfo.thermalState.rawValue
        let deadline = CACurrentMediaTime() + (duration ?? (requestedFPS == 120 ? 10 : 25))
        probe.stopAt = deadline
        while CACurrentMediaTime() < deadline { try await Task.sleep(nanoseconds:250_000_000) }
        view.isPaused=true
        try await Task.sleep(nanoseconds:500_000_000)
        let rows=probe.samples.snapshot()
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        let report:[String:Any]=["runID":UUID().uuidString,"recordedAt":Date().timeIntervalSince1970,"sampleCount":view.sampleCount,"durationRequested":duration ?? (requestedFPS == 120 ? 10 : 25),"component":component,"areaDiffuse":"analytic","requestedFPS":requestedFPS,"screenMaximumFPS":window.screen.maximumFramesPerSecond,"frames":rows,"width":view.drawableSize.width,"height":view.drawableSize.height,
            "thermalStart":thermalStart,"thermalEnd":ProcessInfo.processInfo.thermalState.rawValue,
            "note":"Physical MTKView presented frames with production scene and moving camera; not full training UI or 20-minute acceptance."]
        let reportData=try JSONSerialization.data(withJSONObject:report,options:.prettyPrinted)
        try reportData.write(to:directory.appendingPathComponent(component == "full" ? "presented-frames.json" : "presented-\(component).json"))
        let attachment=XCTAttachment(data:reportData,uniformTypeIdentifier:"public.json")
        attachment.name="presented-frames";attachment.lifetime = .keepAlways
        add(attachment)
        XCTAssertGreaterThan(rows.filter { ($0["presented"] ?? 0)>0 }.count,300)
        XCTAssertEqual(rows.filter { ($0["error"] ?? 0)>0 }.count,0)
        #endif
    }

    private func precomputeBallSamples(_ s: AngleTrainingScene) {
        let alpha = Float(MobileReferenceLighting.ballRoughness * MobileReferenceLighting.ballRoughness)
        let samples = (0..<64).map { i -> String in
            let u = (Float(i) + 0.5) / 64
            let phase = Float(i) * Float(0.61803398875)
            let phi = Float(6.2831853) * (phase - floor(phase))
            let ct = sqrt((1-u)/(1+(alpha*alpha-1)*u))
            let st = sqrt(max(0,1-ct*ct))
            return "float3(\(cos(phi)*st),\(sin(phi)*st),\(ct))"
        }.joined(separator: ",")
            var changed = 0
                for node in s.allBallNodes.values {
                    var children = [node]
                    node.enumerateChildNodes { child, _ in children.append(child) }
                    for child in children {
                        for m in child.geometry?.materials ?? [] {
                            guard var shader = m.shaderModifiers?[.surface], let start = shader.range(of: "float u=(float(i)+0.5)/64.0;"), let end = shader.range(of: "float vh=max(0.0,dot(v,h));") else { continue }
                            shader.replaceSubrange(start.lowerBound..<end.lowerBound, with: "float3 sample=v62Samples[i]; float ct=sample.z; float3 h=normalize(tangent*sample.x+bitangent*sample.y+n*sample.z);\n")
                            shader = shader.replacingOccurrences(of: "for(int i=0;i<64;++i)", with: "const float3 v62Samples[64]={\(samples)};\nfor(int i=0;i<64;++i)")
                            m.shaderModifiers?[.surface] = shader
                            changed += 1
                        }
                    }
                }
            XCTAssertGreaterThan(changed, 0, "Must modify actual ball programs")
    }

    func testReferenceBallSamplePrecomputation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit ball sample comparison")
        for precomputed in [false, true] {
            let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
            if precomputed { precomputeBallSamples(s) }
            for pose in ["entry", "detail", "orbit"] {
                if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(precomputed ? "precomputed" : "reference")-\(pose)")
            }
        }
    }

    func testReferenceHighlightHeadroom() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit integrated output comparison")
        let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
        let ball = try XCTUnwrap(s.cueBallNode)
        let before = ball.geometry?.firstMaterial?.shaderModifiers
        MobileReferenceLighting.applyBall(to: ball, exposureOffset: s.cameraNode.camera?.exposureOffset ?? 0)
        XCTAssertEqual(ball.geometry?.firstMaterial?.shaderModifiers, before)
        var mapped = 0
        s.rootNode.enumerateChildNodes { node, _ in
            for m in node.geometry?.materials ?? [] {
                if let shader = m.shaderModifiers?[.fragment], shader.contains("// v62HighlightHeadroom") {
                    XCTAssertEqual(shader.components(separatedBy: "// v62HighlightHeadroom").count, 2)
                    mapped += 1
                }
            }
        }
        XCTAssertGreaterThan(mapped, 0)
        for pose in ["entry", "detail", "orbit"] {
            if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
            if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "headroom-\(pose)")
        }
    }

    func testReferenceDiffuseWood() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit matte wood transfer")
        for unified in [false, true] {
            let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
            if !unified {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for m in node.geometry?.materials ?? [] where ["Wood", "BlackWood"].contains(m.name ?? "") {
                        m.lightingModel = .physicallyBased
                        m.shaderModifiers?[.surface] = nil
                        m.shaderModifiers?[.fragment] = m.shaderModifiers?[.fragment]?.replacingOccurrences(of: "#pragma body", with: "#pragma body\n_output.color.rgb=max(float3(0.0),_output.color.rgb-_lightingContribution.specular);")
                    }
                }
            }
            for pose in ["entry", "detail", "orbit"] {
                if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(unified ? "unified" : "native")-\(pose)")
            }
        }
    }

    func testReferenceCullingSameRenderer() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit same-renderer culling regression")
        let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
        for (i, key) in s.allBallNodes.keys.sorted().enumerated() {
            guard let node = s.allBallNodes[key] else { continue }
            node.isHidden = false; node.opacity = 1
            node.position = SCNVector3(-0.6+Float(i/4)*0.4,s.surfaceY+AngleSceneCalculator.ballRadius,-0.3+Float(i%4)*0.2)
        }
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = s; renderer.pointOfView = s.cameraNode; renderer.delegate = s.contactOcclusion
        renderer.autoenablesDefaultLighting = false
        var cloth: [(SCNMaterial, String)] = []
        s.tableNode?.enumerateChildNodes { node, _ in
            for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                if let source = m.shaderModifiers?[.surface] { cloth.append((m, source)) }
            }
        }
        XCTAssertFalse(cloth.isEmpty)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for pose in ["entry", "detail", "orbit"] {
            if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
            if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            var pictures: [Data] = []
            for (index, cull) in [false, true, false].enumerated() {
                for (m, source) in cloth { m.shaderModifiers?[.surface] = cull ? source : source.replacingOccurrences(of: "if(shadowPossible)", with: "if(true)") }
                SCNTransaction.flush()
                for _ in 0..<3 { _ = renderer.snapshot(atTime: 0, with: CGSize(width: 1176,height: 2000), antialiasingMode: .multisampling4X) }
                let shot = renderer.snapshot(atTime: 0, with: CGSize(width: 1176,height: 2000), antialiasingMode: .multisampling4X)
                let data = try XCTUnwrap(shot.pngData()); pictures.append(data)
                try data.write(to: directory.appendingPathComponent("same-\(pose)-\(index).png"))
            }
            XCTAssertEqual(pictures[0], pictures[1], "Full vs culled, " + pose)
            XCTAssertEqual(pictures[0], pictures[2], "Full must repeat identically, " + pose)
        }
    }

    func testReferenceResinContactIntegrated() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit final visual regression")
        for baseline in [true, false] {
            let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
            if baseline {
                materials(s) { m in
                    m.shaderModifiers?[.surface] = m.shaderModifiers?[.surface]?.replacingOccurrences(of: "float roughness=\(MobileReferenceLighting.ballRoughness);", with: "float roughness=0.24;")
                }
                s.tableNode?.enumerateChildNodes { node, _ in
                    for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                        for i in 0..<s.allBallNodes.count {
                            m.shaderModifiers?[.surface] = m.shaderModifiers?[.surface]?.replacingOccurrences(of: "(contactBall\(i).w / 0.85)", with: "contactBall\(i).w")
                        }
                    }
                }
            }
            for pose in ["entry", "detail", "orbit"] {
                if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(baseline ? "before" : "after")-\(pose)")
            }
        }
    }

    func testReferenceContactOpacity() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit ambient contact comparison")
        for opaque in [false, true] {
            let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
            if !opaque {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                        for i in 0..<s.allBallNodes.count {
                            m.shaderModifiers?[.surface] = m.shaderModifiers?[.surface]?.replacingOccurrences(of: "(contactBall\(i).w / 0.85)", with: "contactBall\(i).w")
                        }
                    }
                }
            }
            for pose in ["entry", "detail", "orbit"] {
                if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(opaque ? "opaque" : "reference")-\(pose)")
            }
        }
    }

    func testReferenceResinRoughness() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit resin comparison")
        for roughness in [0.24, 0.30, 0.36] {
            let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
            materials(s) { m in
                guard let source = m.shaderModifiers?[.surface] else { XCTFail("Missing ball shader"); return }
                XCTAssertTrue(source.contains("float roughness=\(MobileReferenceLighting.ballRoughness);"))
                m.shaderModifiers?[.surface] = source.replacingOccurrences(of: "float roughness=\(MobileReferenceLighting.ballRoughness);", with: "float roughness=\(roughness);")
            }
            for pose in ["entry", "detail", "orbit"] {
                if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "resin-\(roughness)-\(pose)")
            }
        }
    }

    func testReferenceBroadEnvironment() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit same-energy environment trial")
        for blend in [0.0, 0.5, 1.0] {
            let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
            materials(s) { m in
                guard var source = m.shaderModifiers?[.surface] else { XCTFail("Missing ball shader"); return }
                let worldStart = source.range(of: "float v62World(float3 d)")!
                let worldEnd = source.range(of: "float3 v62Reflection(")!
                source.replaceSubrange(worldStart.lowerBound..<worldEnd.lowerBound, with: "float v62World(float3 d) { return mix(0.06+1.2*pow(1.0-abs(d.y),2.0),0.26,\(blend)); }\n")
                source = source.replacingOccurrences(of: "float3(v62worldIntegral(n.y))", with: "float3(mix(v62worldIntegral(n.y),0.13*(1.0+n.y),\(blend)))")
                m.shaderModifiers?[.surface] = source
            }
            for pose in ["entry", "detail", "orbit"] {
                if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "broad-\(blend)-\(pose)")
            }
        }
    }

    func testReferenceDirectionalEnvironment() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit directional environment trial")
        for directional in [false, true] {
            let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
            if directional {
                materials(s) { m in
                    guard var source = m.shaderModifiers?[.surface] else { XCTFail("Missing ball shader"); return }
                    source = source.replacingOccurrences(of: "float v62World(float3 d)", with: "float v62WorldDirectional(float x) { return ((((((((((((-2.076454092341501e-13*x+1.3513323442700642)*x+5.472566600093564e-13)*x+-3.0455609805230366)*x+-5.434761677512947e-13)*x+2.514576688318056)*x+2.572359244162185e-13)*x+-0.8770661057715977)*x+-5.958595522713467e-14)*x+0.14715318295317417)*x+5.120806073560081e-15)*x+0.04027981597082138)*x+0.14399938964517772); }\nfloat v62World(float3 d)")
                    source = source.replacingOccurrences(of: "pow(1.0-abs(d.y),2.0);", with: "pow(1.0-abs(d.y),2.0)*(1.0+0.8*d.x);")
                    source = source.replacingOccurrences(of: "float3(v62worldIntegral(n.y))", with: "float3(v62worldIntegral(n.y)+n.x*v62WorldDirectional(n.y))")
                    m.shaderModifiers?[.surface] = source
                }
            }
            for pose in ["entry", "detail", "orbit"] {
                if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(directional ? "directional" : "reference")-\(pose)")
            }
        }
    }

    func testReferenceResinEnvironmentBalance() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit resin balance comparison")
        for mode in ["reference", "reflection", "balanced"] {
            let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
            if mode != "reference" {
                materials(s) { m in
                    guard var source = m.shaderModifiers?[.surface] else { XCTFail("Missing ball shader"); return }
                    let marker = "if (reflected.y>0.0001) {"
                    XCTAssertTrue(source.contains(marker))
                    source = source.replacingOccurrences(of: marker, with: "    result *= 0.35;\n" + marker)
                    if mode == "balanced" {
                        let diffuse = "*(1.0-F)+spec;"
                        XCTAssertTrue(source.contains(diffuse))
                        source = source.replacingOccurrences(of: diffuse, with: "*0.96+spec;")
                    }
                    m.shaderModifiers?[.surface] = source
                }
            }
            for pose in ["entry", "detail", "orbit"] {
                if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(mode)-\(pose)")
            }
        }
    }

    func testReferenceFilmIsolation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit film diagnosis")
        for mode in ["reference", "no-environment-specular", "diffuse", "lambert"] {
            let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
            materials(s) { m in
                guard var source = m.shaderModifiers?[.surface] else { XCTFail("Missing ball shader"); return }
                if mode == "no-environment-specular" {
                    source = source.replacingOccurrences(of: "float3 result=float3(v62World(reflected));", with: "float3 result=float3(0.0);")
                    source = source.replacingOccurrences(of: "result=clothRadiance*clamp(r2/(r2+0.028575*0.028575),0.0,1.0);", with: "result=float3(0.0);")
                }
                if mode == "diffuse" || mode == "lambert" {
                    source = source.replacingOccurrences(of: "*(1.0-F)+spec;", with: mode == "lambert" ? ";" : "*(1.0-F);")
                }
                m.shaderModifiers?[.surface] = source
            }
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "film-" + mode)
        }
    }

    func testExportTableShadowMesh() throws {
        let s = try scene(mobile: true)
        let table = try XCTUnwrap(s.tableNode)
        var obj = "# SceneKit world metres; XZ floor, Y up\n", count = 0
        var failure: Error?
        table.enumerateChildNodes { node, _ in
            guard let g = node.geometry, let sourceIndex = g.sources.firstIndex(where: { $0.semantic == .vertex }) else { return }
            let v = g.sources[sourceIndex]
            guard v.usesFloatComponents && v.bytesPerComponent == 4 else { return }
            let channel = g.geometrySourceChannels?[sourceIndex].intValue ?? 0
            v.data.withUnsafeBytes { bytes in
                for i in 0..<v.vectorCount {
                    let j = v.dataOffset + i*v.dataStride
                    let p = node.convertPosition(SCNVector3(bytes.loadUnaligned(fromByteOffset:j,as:Float.self),bytes.loadUnaligned(fromByteOffset:j+4,as:Float.self),bytes.loadUnaligned(fromByteOffset:j+8,as:Float.self)),to:nil)
                    obj += "v \(p.x) \(-p.z) \(p.y)\n"
                }
            }
            do {
                for e in g.elements {
                    for face in try PocketLeatherMesh.decode(e) {
                        let indices = stride(from:channel,to:face.count,by:e.indicesChannelCount).map { String(Int(face[$0])+count+1) }
                        obj += "f " + indices.joined(separator:" ") + "\n"
                    }
                }
            } catch { failure = error }
            count += v.vectorCount
        }
        if let failure { throw failure }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try obj.write(to: directory.appendingPathComponent("table-shadow.obj"),atomically:true,encoding:.utf8)
    }

    func testEntryTiming() async throws {
        let old = ProcessInfo.processInfo.environment["V62_REFERENCE_LIGHTING"]
        setenv("V62_REFERENCE_LIGHTING", "1", 1)
        defer {
            if let old { setenv("V62_REFERENCE_LIGHTING", old, 1) }
            else { unsetenv("V62_REFERENCE_LIGHTING") }
        }
        XCTAssertTrue(MobileReferenceLighting.requested)
        // Match the app's existing background asset warm-up, without retaining a VM.
        await Task.detached(priority: .userInitiated) {
            TableModelLoader.preloadModel()
            TableModelLoader.preloadPocketRegions()
        }.value
        var rows: [[String: Double]] = []
        for i in 0..<3 {
            let vm = PositionPlayViewModel()
            let start = CACurrentMediaTime()
            vm.setupScene(mobileRendering: true)
            XCTAssertNotNil(vm.scene.rootNode.childNode(withName: "reference_room", recursively: false))
            if i == 1 {
                let y = BTTablePhysics.surfaceY + AngleSceneCalculator.ballRadius
                let cue = AngleSceneCalculator.sceneToNormalized(position: SCNVector3(-0.35,y,0.22))
                let target = AngleSceneCalculator.sceneToNormalized(position: SCNVector3(0.55,y,-0.18))
                vm.loadBoard(BoardSnapshot(onTable: [PositionPlayBall.cueKey: CanvasPoint(x: Double(cue.x),y:Double(cue.y)), "_8": CanvasPoint(x:Double(target.x),y:Double(target.y))]))
            }
            while vm.isComputing && CACurrentMediaTime() - start < 45 {
                try await Task.sleep(nanoseconds: 20_000_000)
            }
            XCTAssertFalse(vm.isComputing)
            var row = vm.entryTiming
            row.merge(vm.scene.setupTiming) { _, new in new }
            row["totalMs"] = (CACurrentMediaTime() - start) * 1000
            rows.append(row)
        }
        print("ENTRY_TIMING",rows)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: rows, options: .prettyPrinted).write(to: directory.appendingPathComponent("entry-timing.json"))
    }

    func testRoomCeilingVisibilityAndStyleIsolation() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        var textures: [Data] = []
        for style in RoomStyle.allCases {
            let room = BakedTrainingRoom.make(style: style)
            let ceiling = try XCTUnwrap(room.childNode(withName: "room_ceiling", recursively: false))
            let material = try XCTUnwrap(ceiling.geometry?.firstMaterial)
            let normal = ceiling.simdConvertVector(SIMD3<Float>(0, 0, 1), to: room)
            XCTAssertEqual(normal.y, -1, accuracy: 0.00001)
            XCTAssertEqual(ceiling.position.y, 3.6, accuracy: 0.0001)
            XCTAssertFalse(material.isDoubleSided)
            XCTAssertFalse(ceiling.castsShadow)
            let texture = try XCTUnwrap(material.diffuse.contents as? UIImage)
            textures.append(try XCTUnwrap(texture.pngData()))
            let clone = BakedTrainingRoom.make(style: style)
            let cloneMaterial = try XCTUnwrap(clone.childNode(withName: "room_ceiling", recursively: false)?.geometry?.firstMaterial)
            XCTAssertFalse(material === cloneMaterial)

            let isolated = SCNScene()
            isolated.background.contents = UIColor.black
            isolated.rootNode.addChildNode(ceiling.clone())
            let camera = SCNNode(); camera.camera = SCNCamera()
            camera.camera?.fieldOfView = 60
            isolated.rootNode.addChildNode(camera)
            let renderer = SCNRenderer(device: device, options: nil)
            renderer.scene = isolated; renderer.pointOfView = camera
            for above in [false, true] {
                camera.position = SCNVector3(0, above ? 5.6 : 1.6, 0)
                camera.look(at: SCNVector3(0, 3.6, 0), up: SCNVector3(0, 0, 1), localFront: SCNVector3(0, 0, -1))
                SCNTransaction.flush()
                let image = renderer.snapshot(atTime: 0, with: CGSize(width: 128, height: 128), antialiasingMode: .none)
                let rgba = try XCTUnwrap(MobileReferenceLighting.roomRGBA(image).cgImage?.dataProvider?.data)
                let bytes = CFDataGetBytePtr(rgba)!
                var visible = 0
                for index in 0..<(128 * 128) {
                    if max(bytes[index * 4], bytes[index * 4 + 1], bytes[index * 4 + 2]) > 8 { visible += 1 }
                }
                if above { XCTAssertEqual(visible, 0, "Top-down camera must see through the roof: \(style)") }
                else { XCTAssertEqual(visible, 128 * 128, "Interior must be fully closed: \(style)") }
            }
        }
        XCTAssertEqual(Set(textures).count, RoomStyle.allCases.count)
    }

    func testRoomCeilingVisualComparison() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit ceiling visual review")
        for style in RoomStyle.allCases {
            let s = try scene(mobile: true)
            s.installReferenceRoom(style: style)
            let room = try XCTUnwrap(s.rootNode.childNode(withName: "reference_room", recursively: false))
            let ceiling = try XCTUnwrap(room.childNode(withName: "room_ceiling", recursively: false))
            let texture = try XCTUnwrap(ceiling.geometry?.firstMaterial?.diffuse.contents as? UIImage)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try XCTUnwrap(texture.pngData()).write(to: directory.appendingPathComponent("ceiling-\(style.rawValue)-texture.png"))
            // Fixed room-interior cameras cover a tall tablet, a wide view and the wall junction.
            let poses: [(String, SCNVector3, SCNVector3, CGFloat, CGSize)] = [
                ("portrait", SCNVector3(-3.1, 1.55, 0), SCNVector3(1, 1.1, 0), 76, CGSize(width: 900, height: 1350)),
                ("landscape", SCNVector3(-3.1, 1.55, 1.8), SCNVector3(0, 1.3, 0), 90, CGSize(width: 1400, height: 850)),
                ("ceiling", SCNVector3(-2.8, 1.55, 1.8), SCNVector3(1, 3.4, -0.6), 80, CGSize(width: 1200, height: 850))
            ]
            for (name, eye, target, fov, size) in poses {
                let inspection = SCNNode()
                inspection.position = eye
                inspection.look(at: target)
                s.cameraNode.simdWorldTransform = inspection.simdWorldTransform
                s.cameraNode.camera?.fieldOfView = fov
                s.cameraNode.camera?.projectionDirection = .vertical
                for before in [true, false] {
                    ceiling.isHidden = before
                    SCNTransaction.flush()
                    try capture(s, name: "ceiling-\(style.rawValue)-\(name)-\(before ? "before" : "after")", size: size)
                }
            }
            s.setCameraMode(.topDown2D, animated: false)
            XCTAssertTrue(room.isHidden)
            s.setCameraMode(.perspective3D, animated: false)
            XCTAssertFalse(room.isHidden)
            XCTAssertFalse(ceiling.isHidden)
        }
    }

    func testRoomLightPreferenceIsIndependentOfStyle() throws {
        let suite = "test.roomLight." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let prefs = UserPreferences(defaults: defaults)
        XCTAssertEqual(prefs.roomMainLight, .on)
        prefs.roomMainLight = .off
        for style in RoomStyle.allCases {
            prefs.roomStyle = style
            let restored = UserPreferences(defaults: defaults)
            XCTAssertEqual(restored.roomStyle, style)
            XCTAssertEqual(restored.roomMainLight, .off)
        }
        prefs.roomMainLight = .on
        XCTAssertEqual(RoomMainLight.selected(in: defaults), .on)
        defaults.set("unknown", forKey: RoomMainLight.preferenceKey)
        XCTAssertEqual(RoomMainLight.selected(in: defaults), .on)
    }

    func testRoomLightChangesOnlyTheSurroundings() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let s = AngleTrainingScene()
        s.configureDailyClearanceRendering(asynchronousReflection: false)
        s.setupScene(recipe: .liveReference)
        s.setCameraMode(.perspective3D, animated: false)
        s.hideAllBalls()
        let y = s.surfaceY + AngleSceneCalculator.ballRadius
        s.showBall(key: PositionPlayBall.cueKey, scenePosition: SCNVector3(-0.1, y, 0))
        s.showBall(key: "_8", scenePosition: SCNVector3(0.1, y, 0))
        // A relative look(at:) reuses the previous roll when alternating directions.
        // Give each shot a fixed transform and explicit world up, as in the settings preview.
        func viewport(from position: SCNVector3, at target: SCNVector3) -> SCNRenderer {
            let camera = SCNNode()
            camera.camera = SCNCamera()
            camera.camera?.zNear = 0.01
            camera.camera?.fieldOfView = 60
            camera.position = position
            camera.look(at: target, up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
            let renderer = SCNRenderer(device: device, options: nil)
            renderer.scene = s
            renderer.pointOfView = camera
            renderer.autoenablesDefaultLighting = false
            return renderer
        }
        let wide = viewport(from: SCNVector3(-3.2, 1.8, -1.2), at: SCNVector3(0, 1.15, 0))
        let detailView = viewport(from: SCNVector3(0, y + 0.38, 0.12), at: SCNVector3(0, y, 0))
        func pixels(_ image: UIImage) throws -> Data {
            let cg = try XCTUnwrap(image.cgImage)
            let context = try XCTUnwrap(CGContext(data: nil, width: cg.width, height: cg.height,
                bitsPerComponent: 8, bytesPerRow: cg.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
            return Data(bytes: try XCTUnwrap(context.data), count: cg.width * cg.height * 4)
        }
        func material(_ part: String, _ room: SCNNode) throws -> SCNMaterial {
            var result: SCNMaterial?
            room.childNode(withName: part, recursively: false)?.enumerateChildNodes { node, _ in
                if let material = node.geometry?.firstMaterial { result = material }
            }
            return try XCTUnwrap(result)
        }
        for style in RoomStyle.allCases {
            s.installReferenceRoom(style: style, mainLight: .on)
            let room = try XCTUnwrap(s.rootNode.childNode(withName: "reference_room", recursively: false))
            let table = try XCTUnwrap(s.tableNode)
            let probe = try XCTUnwrap(s.roomReflectionProbe)
            let inputs = RoomReflectionProbe.Inputs(style: style, scene: s)
            let lights = s.rootNode.childNodes.compactMap { $0.light }.map(ObjectIdentifier.init)
            let balls = s.allBallNodes.mapValues(ObjectIdentifier.init)
            let parts = try ["room_perimeter", "room_floor"].map { try material($0, room) }
            let maps = try parts.map { try XCTUnwrap($0.diffuse.contents as? UIImage) }
            let peer = BakedTrainingRoom.make(style: style, mainLight: .on)
            var geometry = [ObjectIdentifier]()
            room.enumerateChildNodes { node, _ in
                XCTAssertNil(node.light)
                if let g = node.geometry { geometry.append(ObjectIdentifier(g)) }
            }
            var overview: Data?
            var litTable: Data?
            for mode in [RoomMainLight.on, .off, .on] {
                s.installReferenceRoom(style: style, mainLight: mode)
                XCTAssertTrue(room === s.rootNode.childNode(withName: "reference_room", recursively: false))
                XCTAssertTrue(s.tableNode === table)
                XCTAssertTrue(s.roomReflectionProbe === probe)
                XCTAssertEqual(s.installedRoomMainLight, mode)
                XCTAssertEqual(inputs, RoomReflectionProbe.Inputs(style: style, scene: s))
                XCTAssertEqual(s.rootNode.childNodes.compactMap { $0.light }.map(ObjectIdentifier.init), lights)
                XCTAssertEqual(s.allBallNodes.mapValues(ObjectIdentifier.init), balls)
                var installed = [ObjectIdentifier]()
                room.enumerateChildNodes { node, _ in
                    if let g = node.geometry { installed.append(ObjectIdentifier(g)) }
                }
                XCTAssertEqual(installed, geometry)
                if mode == .off {
                    for (index, part) in parts.enumerated() {
                        XCTAssertFalse(part.diffuse.contents as? UIImage === maps[index])
                    }
                    let other = try material("room_floor", peer)
                    XCTAssertTrue(other.diffuse.contents as? UIImage === maps[1])
                }
                SCNTransaction.flush()
                let image = wide.snapshot(atTime: 0, with: CGSize(width: 960, height: 614), antialiasingMode: .none)
                let close = detailView.snapshot(atTime: 0, with: CGSize(width: 384, height: 224), antialiasingMode: .none)
                if mode == .off || overview == nil {
                    for (name, capture) in [("room", image), ("table", close)] {
                        let shot = XCTAttachment(image: capture)
                        shot.name = "\(name)-\(style.rawValue)-\(mode.rawValue)"
                        shot.lifetime = .keepAlways
                        add(shot)
                    }
                }
                let fullFrame = try pixels(image)
                if let overview { XCTAssertNotEqual(fullFrame, overview) }
                overview = fullFrame
                let patch = try pixels(close)
                if let litTable {
                    let changed = zip(patch, litTable).reduce(0) { $0 + ($1.0 == $1.1 ? 0 : 1) }
                    XCTAssertEqual(patch.count, litTable.count)
                    XCTAssertEqual(changed, 0, "\(style.rawValue) \(mode.rawValue) cloth and balls must remain pixel-identical")
                } else {
                    litTable = patch
                }
            }
        }
    }

    func testRoomCacheIsolation() throws {
        let first = BakedTrainingRoom.make(style: .tournament)
        let second = BakedTrainingRoom.make(style: .tournament)
        func floorMaterial(_ room: SCNNode) throws -> SCNMaterial {
            var material: SCNMaterial?
            room.childNode(withName: "room_floor", recursively: false)?.enumerateChildNodes { n,_ in
                if let m = n.geometry?.firstMaterial { material = m }
            }
            return try XCTUnwrap(material)
        }
        let a = try floorMaterial(first), b = try floorMaterial(second)
        XCTAssertFalse(a === b)
        a.transparency = 0.25
        first.isHidden = true
        XCTAssertEqual(b.transparency, 1)
        XCTAssertFalse(second.isHidden)
        let third = BakedTrainingRoom.make(style: .tournament)
        XCTAssertEqual(try floorMaterial(third).transparency, 1)
    }

    func testRoomAssetsMatchEightBySixMetreContract() throws {
        for style in RoomStyle.allCases {
            let room = BakedTrainingRoom.make(style: style)
            var floorPoints: [SIMD3<Float>] = [], perimeterPoints: [SIMD3<Float>] = []
            for part in ["floor", "perimeter"] {
                let container = try XCTUnwrap(room.childNode(withName: "room_" + part, recursively: false))
                container.enumerateChildNodes { node, _ in
                    guard let source = node.geometry?.sources(for: .vertex).first else { return }
                    XCTAssertEqual(source.bytesPerComponent, 4)
                    source.data.withUnsafeBytes { bytes in
                        for index in 0..<source.vectorCount {
                            let offset = source.dataOffset + index * source.dataStride
                            let point = SIMD3<Float>(bytes.loadUnaligned(fromByteOffset: offset, as: Float.self),
                                bytes.loadUnaligned(fromByteOffset: offset + 4, as: Float.self),
                                bytes.loadUnaligned(fromByteOffset: offset + 8, as: Float.self))
                            let world = node.simdConvertPosition(point, to: room)
                            if part == "floor" { floorPoints.append(world) }
                            else { perimeterPoints.append(world) }
                        }
                    }
                }
            }
            XCTAssertFalse(floorPoints.isEmpty); XCTAssertFalse(perimeterPoints.isEmpty)
            func span(_ points: [SIMD3<Float>], _ axis: Int) -> Float {
                (points.map { $0[axis] }.max() ?? 0) - (points.map { $0[axis] }.min() ?? 0)
            }
            XCTAssertEqual(span(floorPoints, 0), 8, accuracy: 0.0001, style.rawValue)
            XCTAssertEqual(span(floorPoints, 2), 6, accuracy: 0.0001, style.rawValue)
            XCTAssertEqual(span(perimeterPoints, 1), 3.6, accuracy: 0.0001, style.rawValue)
            XCTAssertEqual(BakedTrainingRoom.cameraSafeHalfExtents.x + 0.35, span(floorPoints, 0)/2, accuracy: 0.0001)
            XCTAssertEqual(BakedTrainingRoom.cameraSafeHalfExtents.y + 0.35, span(floorPoints, 2)/2, accuracy: 0.0001)
            for point in perimeterPoints {
                XCTAssertLessThanOrEqual(abs(point.x), 4.201)
                XCTAssertLessThanOrEqual(abs(point.z), 3.201)
            }
        }
    }

    func testRoomLightingCalibrationComparison() throws {
        let path = ProcessInfo.processInfo.environment["V62_ROOM_CANDIDATE_DIR"]
        try XCTSkipUnless(path != nil, "Explicit offline room lighting candidate required")
        let root = URL(fileURLWithPath: try XCTUnwrap(path))
        var stylesChecked = 0
        for style in RoomStyle.allCases {
            guard FileManager.default.fileExists(atPath: root.appendingPathComponent("Room_" + style.rawValue + ".blend").path) else { continue }
            stylesChecked += 1
            for candidate in [false, true] {
                let s = try scene(mobile: true)
                MobileReferenceLighting.apply(to: s)
                s.installReferenceRoom(style: style)
                if candidate {
                    let room = try XCTUnwrap(s.rootNode.childNode(withName: "reference_room", recursively: true))
                    for part in ["floor", "perimeter"] {
                        let image = try XCTUnwrap(UIImage(contentsOfFile: root.appendingPathComponent(style.rawValue + "_" + part + ".png").path))
                        let node = try XCTUnwrap(room.childNode(withName: "room_" + part, recursively: true))
                        var template: SCNMaterial?
                        node.enumerateChildNodes { child, _ in
                            if let material = child.geometry?.firstMaterial { template = material }
                        }
                        let material = try XCTUnwrap(template?.copy() as? SCNMaterial)
                        material.diffuse.contents = MobileReferenceLighting.roomRGBA(image)
                        let asset = try SCNScene(url: root.appendingPathComponent("Room_" + style.rawValue + "_" + part + ".usdz"), options: nil)
                        node.childNodes.forEach { $0.removeFromParentNode() }
                        node.transform = asset.rootNode.transform
                        for child in asset.rootNode.childNodes { node.addChildNode(child.clone()) }
                        node.enumerateChildNodes { child, _ in
                            child.castsShadow = false
                            if part == "floor" { child.renderingOrder = -10 }
                            child.geometry?.materials = [material]
                        }
                    }
                }
                s.updateCueStick(cueBallPosition: SCNVector3(-0.45,s.surfaceY+AngleSceneCalculator.ballRadius,0), aimDirection: SCNVector3(0.8,0,0.12))
                let stem = style.rawValue + (candidate ? "-matched" : "-baseline")
                try capture(s, name: stem + "-entry")
                s.cameraRig?.handleObservationPan(deltaX: 600)
                s.cameraRig?.handleObservationPinch(scale: 0.5)
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: stem + "-wide")
                // Asset inspection only; production camera and gesture policy are untouched.
                let inspection = SCNNode()
                inspection.position = SCNVector3(2.8,1.05,1.8)
                inspection.look(at: SCNVector3(4.85,1.05,1.8))
                s.cameraNode.simdWorldTransform = inspection.simdWorldTransform
                s.cameraNode.camera?.fieldOfView = 50
                try capture(s, name: stem + "-rack")
            }
        }
        XCTAssertGreaterThan(stylesChecked, 0, "No completed room bake was compared")
    }

    #if DEBUG
    func testPosterLanguageIsIsolatedAndFitsEachPrint() throws {
        let room = BakedTrainingRoom.make(style: .tournament)
        let other = BakedTrainingRoom.make(style: .tournament)
        func check(_ room: SCNNode, expected: CueLanguage) throws {
            let gallery = try XCTUnwrap(room.childNode(withName: "room_posters", recursively: false))
            XCTAssertEqual(gallery.childNodes.count, 8)
            var allKeys = Set<String>()
            for poster in gallery.childNodes {
                let image = try XCTUnwrap(poster.childNode(withName: "poster_print", recursively: false))
                let plane = try XCTUnwrap(image.geometry as? SCNPlane)
                let landscape = poster.name == "room_poster_practice" || poster.name == "room_poster_calm"
                let width = landscape ? 1.30 : 0.64
                let height = landscape ? 0.65 : 0.96
                let frame = CGRect(x: -width / 2, y: -height / 2, width: width, height: height)
                let photo = CGRect(x: CGFloat(image.position.x) - plane.width / 2,
                                   y: CGFloat(image.position.y) - plane.height / 2,
                                   width: plane.width, height: plane.height)
                var boxes = [CGRect]()
                for label in poster.childNodes {
                    guard let text = label.geometry as? SCNText else { continue }
                    let name = try XCTUnwrap(label.name)
                    let key = try XCTUnwrap(CueLanguage.Key(rawValue: name))
                    XCTAssertTrue(allKeys.insert(name).inserted)
                    XCTAssertEqual(text.string as? String, expected.text(key), name)
                    let bounds = text.boundingBox
                    let low = label.convertPosition(bounds.min, to: poster)
                    let high = label.convertPosition(bounds.max, to: poster)
                    let box = CGRect(x: CGFloat(low.x), y: CGFloat(low.y), width: CGFloat(high.x - low.x),
                                     height: CGFloat(high.y - low.y))
                    XCTAssertFalse(box.isEmpty, name)
                    XCTAssertTrue(frame.contains(box), name)
                    XCTAssertFalse(photo.intersects(box), name)
                    XCTAssertFalse(boxes.contains { $0.intersects(box) }, name)
                    boxes.append(box)
                }
                XCTAssertEqual(boxes.count, 2)
            }
            XCTAssertEqual(allKeys.count, 16)
        }
        try check(room, expected: .simplified)
        for language in [CueLanguage.english, .traditional, .simplified] {
            BakedTrainingRoom.updatePosterText(in: room, language: language)
            try check(room, expected: language)
            try check(other, expected: .simplified)
        }
    }
    #endif

    func testPostersCoverFourWallsAndFollowRoomStyle() throws {
        for style in RoomStyle.allCases {
            let s = try scene(mobile: true)
            MobileReferenceLighting.apply(to: s)
            s.installReferenceRoom(style: style)
            let room = try XCTUnwrap(s.rootNode.childNode(withName: "reference_room", recursively: false))
            let gallery = try XCTUnwrap(room.childNode(withName: "room_posters", recursively: false))
            XCTAssertEqual(gallery.childNodes.count, 8)
            var wallNormals = Set<String>()
            try capture(s, name: "posters-\(style.rawValue)-entry")
            for poster in gallery.childNodes {
                let captions = poster.childNodes.compactMap { $0.geometry as? SCNText }
                XCTAssertEqual(captions.count, 2)
                for caption in captions {
                    let content = try XCTUnwrap(caption.string as? String)
                    XCTAssertFalse(content.isEmpty, "Room cache cloning must preserve poster captions")
                    XCTAssertGreaterThan(caption.boundingBox.max.x, caption.boundingBox.min.x)
                }
                let p = poster.simdWorldPosition
                let normal = simd_normalize(poster.simdConvertVector(SIMD3<Float>(0, 0, 1), to: nil))
                let wallAxis = abs(normal.x) > 0.5 ? SIMD3<Float>(-p.x,0,0) : SIMD3<Float>(0,0,-p.z)
                XCTAssertGreaterThan(simd_dot(normal, simd_normalize(wallAxis)), 0.99,
                                     "Print normal must face inward, independent of room dimensions")
                wallNormals.insert("\(Int(normal.x.rounded())),\(Int(normal.z.rounded()))")
                let face = try XCTUnwrap(poster.childNode(withName: "poster_print", recursively: false))
                let material = try XCTUnwrap(face.geometry?.firstMaterial)
                XCTAssertTrue(material.name?.hasPrefix("Poster_\(style.rawValue)_") == true)
                let image = try XCTUnwrap(material.diffuse.contents as? UIImage)
                let plane = try XCTUnwrap(face.geometry as? SCNPlane)
                XCTAssertEqual(image.size.width / image.size.height, plane.width / plane.height, accuracy: 0.01)
                XCTAssertFalse(material.isDoubleSided)
                XCTAssertFalse(face.castsShadow)
                s.cameraNode.simdPosition = p + normal * 2.4 + SIMD3<Float>(0, 0.05, 0)
                s.cameraNode.look(at: SCNVector3(p))
                s.cameraNode.camera?.fieldOfView = 55
                SCNTransaction.flush()
                try capture(s, name: "posters-\(style.rawValue)-\(poster.name!)")
            }
            XCTAssertEqual(wallNormals, ["1,0", "-1,0", "0,1", "0,-1"])
            let wallPairs = [["practice", "control"], ["calm", "enjoy"],
                             ["again", "angle"], ["next", "route"]]
            for pair in wallPairs {
                let first = try XCTUnwrap(gallery.childNode(withName: "room_poster_" + pair[0], recursively: false))
                let second = try XCTUnwrap(gallery.childNode(withName: "room_poster_" + pair[1], recursively: false))
                let center = (first.simdWorldPosition + second.simdWorldPosition) / 2
                let normal = simd_normalize(first.simdConvertVector(SIMD3<Float>(0, 0, 1), to: nil))
                s.cameraNode.simdPosition = center + normal * 4.8
                s.cameraNode.look(at: SCNVector3(center))
                SCNTransaction.flush()
                s.cameraNode.camera?.fieldOfView = 38
                try capture(s, name: "posters-\(style.rawValue)-wall-\(pair[0])", size: CGSize(width: 1800, height: 1200))
            }
            s.setCameraMode(.topDown2D, animated: false)
            XCTAssertTrue(room.isHidden)
        }
    }

    func testBakedRoomStyleViews() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil)
        for style in RoomStyle.allCases {
            let s = try scene(mobile: true)
            MobileReferenceLighting.apply(to: s)
            s.installReferenceRoom(style: style)
            s.updateCueStick(cueBallPosition: SCNVector3(-0.45,s.surfaceY+AngleSceneCalculator.ballRadius,0), aimDirection: SCNVector3(0.8,0,0.12))
            try capture(s, name: "baked-" + style.rawValue + "-entry")
            s.cameraRig?.handleObservationPan(deltaX: 600)
            s.cameraRig?.handleObservationPinch(scale: 0.5)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "baked-" + style.rawValue + "-wide")
            let inspection = SCNNode()
            inspection.position = SCNVector3(2.8,1.05,1.8)
            inspection.look(at: SCNVector3(4.85,1.05,1.8))
            s.cameraNode.simdWorldTransform = inspection.simdWorldTransform
            s.cameraNode.camera?.fieldOfView = 50
            try capture(s, name: "baked-" + style.rawValue + "-rack")
        }
    }

    func testRoomCarpetStyleComparison() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil)
        for style in RoomStyle.allCases {
            let s = try scene(mobile: true)
            s.installReferenceRoom(style: style)
            let room = try XCTUnwrap(s.rootNode.childNode(withName: "reference_room", recursively: false))
            let floor = try XCTUnwrap(room.childNode(withName: "room_floor", recursively: false))
            var floorMaterials: [SCNMaterial] = []
            floor.enumerateChildNodes { node, _ in
                floorMaterials.append(contentsOf: node.geometry?.materials ?? [])
            }
            XCTAssertFalse(floorMaterials.isEmpty)
            let shaders = try floorMaterials.map { try XCTUnwrap($0.shaderModifiers?[.surface]) }
            let yarnTransforms = floorMaterials.map { $0.multiply.contentsTransform }
            for shader in shaders { XCTAssertTrue(shader.contains("// roomCarpetPattern:")) }
            s.cameraRig?.handleObservationPan(deltaX: 600)
            s.cameraRig?.handleObservationPinch(scale: 0.5)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            for pose in ["wide", "floor"] {
                if pose == "floor" {
                    let inspection = SCNNode()
                    inspection.position = SCNVector3(2.8, 1.8, 2.0)
                    inspection.look(at: SCNVector3(4.1, 0, 0.4))
                    s.cameraNode.simdWorldTransform = inspection.simdWorldTransform
                    s.cameraNode.camera?.fieldOfView = 65
                }
                for original in [true, false] {
                    for (index, material) in floorMaterials.enumerated() {
                        let shader = shaders[index]
                        material.multiply.contentsTransform = original
                            ? SCNMatrix4MakeScale(10 / 0.30, 8 / 0.30, 1) : yarnTransforms[index]
                        material.shaderModifiers = [.surface: original
                            ? shader.components(separatedBy: "// roomCarpetPattern:")[0] : shader]
                    }
                    SCNTransaction.flush()
                    try capture(s, name: "carpet-\(style.rawValue)-\(pose)-\(original ? "before" : "after")")
                }
            }
            s.setCameraMode(.topDown2D, animated: false)
            XCTAssertTrue(room.isHidden)
        }
    }

    func testRoomStyleSelection() throws {
        let suite = "RoomStyleTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertEqual(UserPreferences(defaults: defaults).roomStyle, .tournament)
        let prefs = UserPreferences(defaults: defaults); prefs.roomStyle = .walnut
        XCTAssertEqual(UserPreferences(defaults: defaults).roomStyle, .walnut)
        defaults.set("future-unknown", forKey: RoomStyle.preferenceKey)
        XCTAssertEqual(UserPreferences(defaults: defaults).roomStyle, .tournament)
        let s = try scene(mobile: true)
        MobileReferenceLighting.apply(to: s)
        let camera = s.cameraNode.simdWorldTransform
        let ball = try XCTUnwrap(s.allBallNodes.values.first)
        func ballMaterial() -> SCNMaterial? {
            var result = ball.geometry?.firstMaterial
            ball.enumerateChildNodes { node, stop in
                if let material = node.geometry?.firstMaterial { result = material; stop.pointee = true }
            }
            return result
        }
        let material = try XCTUnwrap(ballMaterial())
        for style in [RoomStyle.tournament, .walnut, .eastern, .tournament] {
            s.installReferenceRoom(style: style)
            let room = try XCTUnwrap(s.rootNode.childNode(withName: "reference_room", recursively: false))
            XCTAssertEqual(s.installedReferenceRoomStyle, style)
            XCTAssertEqual(s.rootNode.childNodes.filter { $0.name == "reference_room" }.count, 1)
            s.installReferenceRoom(style: style)
            XCTAssertTrue(room === s.rootNode.childNode(withName: "reference_room", recursively: false))
            XCTAssertEqual(s.cameraNode.simdWorldTransform, camera)
            XCTAssertTrue(material === ballMaterial())
            if ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil { try capture(s, name: "style-" + style.rawValue) }
            s.setCameraMode(.topDown2D, animated: false)
            XCTAssertTrue(room.isHidden)
            s.setCameraMode(.perspective3D, animated: false)
        }
    }

    func testReferenceCarpetRoomViews() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit room evidence")
        let s = try scene(mobile: true)
        MobileReferenceLighting.apply(to: s)
        MobileReferenceLighting.applySurfaceFinishes(to: s)
        let room = try XCTUnwrap(s.rootNode.childNode(withName: "reference_room", recursively: false))
        let ground = try XCTUnwrap(s.rootNode.childNode(withName: "ground_visual", recursively: false))
        let cameraBefore = s.cameraNode.simdWorldTransform
        s.installReferenceRoom()
        XCTAssertEqual(s.rootNode.childNodes.filter { $0.name == "reference_room" }.count, 1)
        XCTAssertEqual(s.cameraNode.simdWorldTransform, cameraBefore)
        XCTAssertEqual(room.childNodes.count, 3)
        XCTAssertNil(ground.geometry, "The imported floor must replace the old coplanar plane")
        let bounds = room.boundingBox
        XCTAssertEqual(bounds.min.x, -5.2, accuracy: 0.02)
        XCTAssertEqual(bounds.max.x, 5.2, accuracy: 0.02)
        XCTAssertEqual(bounds.max.y, 3.6, accuracy: 0.02)
        XCTAssertEqual(bounds.min.z, -4.2, accuracy: 0.02)
        XCTAssertEqual(bounds.max.z, 4.2, accuracy: 0.02)
        room.enumerateChildNodes { node, _ in
            XCTAssertNil(node.light); XCTAssertNil(node.camera)
            if let geometry = node.geometry {
                XCTAssertEqual(geometry.materials.count, 1)
                XCTAssertEqual(geometry.firstMaterial?.lightingModel, .constant)
            }
        }
        s.updateCueStick(cueBallPosition: SCNVector3(-0.45,s.surfaceY+AngleSceneCalculator.ballRadius,0), aimDirection: SCNVector3(0.8,0,0.12))
        for pose in ["entry", "detail", "orbit", "wide"] {
            if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
            if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 600) }
            if pose == "wide" { s.cameraRig?.handleObservationPinch(scale: 0.25) }
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            room.isHidden = true
            try capture(s, name: "carpet-\(pose)")
            room.isHidden = false
            try capture(s, name: "room-\(pose)")
        }
        for mode in [AngleTrainingScene.CameraMode.topDown2D, .topDown2DRotated] {
            s.setCameraMode(mode, animated: false)
            XCTAssertTrue(room.isHidden); XCTAssertTrue(ground.isHidden)
        }
        try capture(s, name: "room-topdown")
        s.setCameraMode(.perspective3D, animated: false)
        XCTAssertFalse(room.isHidden); XCTAssertFalse(ground.isHidden)
    }

    func testReferenceSurfaceFinishComparison() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit finishes")
        for candidate in [false,true] {
            let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
            if candidate { MobileReferenceLighting.applySurfaceFinishes(to:s) }
            s.updateCueStick(cueBallPosition:SCNVector3(-0.45,s.surfaceY+AngleSceneCalculator.ballRadius,0),aimDirection:SCNVector3(0.8,0,0.12))
            for pose in ["entry","detail","orbit"] {
                if pose == "detail" { s.cameraRig?.handleObservationPinch(scale:2) }
                if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX:180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime:1/60) }
                try capture(s,name:"\(candidate ? "candidate" : "reference")-\(pose)")
            }
            if candidate {
                let ground = try XCTUnwrap(s.rootNode.childNode(withName:"ground_visual",recursively:false))
                XCTAssertEqual(ground.position.y,BTSceneLayout.groundLevelY)
                s.setCameraMode(.topDown2D,animated:false);XCTAssertTrue(ground.isHidden)
                s.setCameraMode(.perspective3D,animated:false);XCTAssertFalse(ground.isHidden)
            }
        }
    }

    func testReferenceFinishCoverage() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit finish coverage")
        let s = try scene(mobile:true);MobileReferenceLighting.apply(to:s)
        MobileReferenceLighting.applySurfaceFinishes(to:s)
        for (i,key) in s.allBallNodes.keys.sorted().enumerated() {
            let n = try XCTUnwrap(s.allBallNodes[key]);n.isHidden=false;n.opacity=1
            n.position=SCNVector3(-0.6+Float(i/4)*0.4,s.surfaceY+AngleSceneCalculator.ballRadius,-0.3+Float(i%4)*0.2)
        }
        XCTAssertEqual(s.allBallNodes.count,16)
        materials(s) { m in XCTAssertTrue(m.shaderModifiers?[.surface]?.contains("float roughness=0.34;") == true) }
        let markers=s.addPocketMarkers();XCTAssertEqual(markers.count,6)
        for marker in markers {
            let leather=try XCTUnwrap(marker as? PocketLeatherMarker)
            for style in PocketLeatherMarker.Style.allCases { leather.show(style);XCTAssertEqual(leather.style,style) }
            leather.show(.target)
        }
        var selectedCount=0
        s.tableNode?.enumerateChildNodes { n,_ in
            for m in n.geometry?.materials ?? [] where m.name == "Leather" {
                if let src=m.shaderModifiers?[.surface], let tint=src.range(of:"_surface.diffuse.rgb = clamp"),let lighting=src.range(of:"// v62SatinFinish") {
                    XCTAssertLessThan(tint.lowerBound,lighting.lowerBound);selectedCount += 1
                }
            }
        }
        XCTAssertGreaterThan(selectedCount,0)
        for pose in ["entry","detail","orbit"] {
            if pose == "detail" { s.cameraRig?.handleObservationPinch(scale:2) }
            if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX:180) }
            for _ in 0..<120 { s.cameraRig?.update(deltaTime:1/60) }
            try capture(s,name:"all16-\(pose)")
        }
    }

    func testReferenceMaterialInventory() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit inventory")
        let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
        var rows: [[String: String]] = []
        s.rootNode.enumerateChildNodes { n, _ in
            for m in n.geometry?.materials ?? [] {
                rows.append(["node": n.name ?? "", "material": m.name ?? "", "diffuse": String(describing:m.diffuse.contents), "roughness": String(describing:m.roughness.contents), "normal":String(describing:m.normal.contents), "model":m.lightingModel.rawValue])
            }
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: rows, options:.prettyPrinted).write(to: directory.appendingPathComponent("inventory.json"))
    }

    func testReferenceLightingBalanceSweep() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit lighting grid")
        for top in [0.50, 0.70, 0.85, 1.0] {
            for fill in [1.0, 1.3, 1.6, 2.0] {
                let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
                var seen = Set<ObjectIdentifier>()
                var changed = 0
                s.rootNode.enumerateChildNodes { node, _ in
                    if node.name == "S267AreaPanel" { node.light?.intensity *= CGFloat(top) }
                    for m in node.geometry?.materials ?? [] where seen.insert(ObjectIdentifier(m)).inserted {
                        guard var mods = m.shaderModifiers else { continue }
                        for key in [SCNShaderModifierEntryPoint.surface, .fragment] {
                            guard var source = mods[key] else { continue }
                            if source.contains("44.5714854") { changed += 1 }
                            source = source.replacingOccurrences(of: "44.5714854", with: String(MobileReferenceLighting.rig.radiance * top))
                            source = source.replacingOccurrences(of: "+0.26", with: "+(0.26*\(fill))")
                            source = source.replacingOccurrences(of: "float3(v62worldIntegral(n.y))", with: "(float3(v62worldIntegral(n.y))*\(fill))")
                            mods[key] = source
                        }
                        m.shaderModifiers = mods
                    }
                }
                XCTAssertGreaterThan(changed, 2)
                for pose in ["entry", "detail", "orbit"] {
                    if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                    if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                    for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                    try capture(s, name: "t\(Int((top*100).rounded()))-f\(Int((fill*100).rounded()))-\(pose)")
                }
            }
        }
    }

    func testReferenceInstalledBalanceTrial() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit installed trial")
        XCTAssertTrue(MobileReferenceLighting.balanceTrialRequested)
        let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
        for pose in ["entry", "detail", "orbit"] {
            if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
            if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "trial-\(pose)")
        }
    }

    func testReferenceCalibratedRatios() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit lighting grid")
        let pairs: [(String, Double, Double)] = [
            ("baseline", 1, 1),
            ("limit", 1.5321798315159696, 0.0),
            ("4-1", 1.4029335211389857, 0.24286209796566752),
            ("2-1", 1.1691112676158215, 0.6822290932482533),
            ("1-1", 0.8768334507118661, 1.2314378373514854),
            ("1-2", 0.5845556338079108, 1.7806465814547177),
            ("1-4", 0.35073338028474643, 2.220013576737303)
        ]
        for (label, top, fill) in pairs {
            for gray in [false, true] {
                let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
                var seen = Set<ObjectIdentifier>()
                var changed = 0
                s.rootNode.enumerateChildNodes { node, _ in
                    if node.name == "S267AreaPanel" { node.light?.intensity *= CGFloat(top) }
                    for m in node.geometry?.materials ?? [] where seen.insert(ObjectIdentifier(m)).inserted {
                        guard var mods = m.shaderModifiers else { continue }
                        for key in [SCNShaderModifierEntryPoint.surface, .fragment] {
                            guard var source = mods[key] else { continue }
                            if source.contains("44.5714854") { changed += 1 }
                            source = source.replacingOccurrences(of: "44.5714854", with: String(MobileReferenceLighting.rig.radiance * top))
                            source = source.replacingOccurrences(of: "+0.26", with: "+(0.26*\(fill))")
                            source = source.replacingOccurrences(of: "float3(v62worldIntegral(n.y))", with: "(float3(v62worldIntegral(n.y))*\(fill))")
                            mods[key] = source
                        }
                        m.shaderModifiers = mods
                    }
                }
                if gray {
                    materials(s) { m in
                        guard let source = m.shaderModifiers?[.surface] else { XCTFail("Missing ball shader"); return }
                        XCTAssertTrue(source.contains("float3 albedo=_surface.diffuse.rgb;"))
                        m.shaderModifiers?[.surface] = source.replacingOccurrences(of: "float3 albedo=_surface.diffuse.rgb;", with: "float3 albedo=float3(0.18);")
                    }
                }
                XCTAssertGreaterThan(changed, 2)
                for pose in ["entry", "detail", "orbit"] {
                    if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                    if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                    for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                    try capture(s, name: "\(label)-\(gray ? "gray" : "ball")-\(pose)")
                }
            }
        }
    }

    func testReferenceBallContributionStages() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit ball contribution diagnosis")
        let final = "_surface.diffuse.rgb=albedo*(v62PanelDiffuse(p,n)/3.14159265+env)*(1.0-F)+spec;"
        for mode in ["reference", "direct", "indirect", "diffuse", "specular", "no-shoulder", "albedo"] {
            let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
            materials(s) { m in
                guard var source = m.shaderModifiers?[.surface] else { XCTFail("Missing ball shader"); return }
                XCTAssertTrue(source.contains(final))
                let output: String
                switch mode {
                case "direct": output = "albedo*v62PanelDiffuse(p,n)/3.14159265*(1.0-F)"
                case "indirect": output = "albedo*env*(1.0-F)"
                case "diffuse": output = "albedo*(v62PanelDiffuse(p,n)/3.14159265+env)*(1.0-F)"
                case "specular": output = "spec"
                case "albedo": output = "albedo"
                default: output = "albedo*(v62PanelDiffuse(p,n)/3.14159265+env)*(1.0-F)+spec"
                }
                source = source.replacingOccurrences(of: final, with: "_surface.diffuse.rgb=" + output + ";")
                m.shaderModifiers?[.surface] = source
                if mode == "no-shoulder" {
                    XCTAssertTrue(m.shaderModifiers?[.fragment]?.contains("v62HighlightHeadroom") == true)
                    m.shaderModifiers?[.fragment] = nil
                }
            }
            for pose in ["entry", "detail", "orbit"] {
                if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(mode)-\(pose)")
            }
        }
    }

    func testReferenceTableBounceIsolation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit table bounce diagnosis")
        for mode in ["reference", "neutral", "candidate"] {
            let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
            if mode != "candidate" {
                materials(s) { m in
                    guard var source = m.shaderModifiers?[.surface] else { XCTFail("Missing ball shader"); return }
                    let marker = "env=float3(v62worldIntegral(n.y))+clothRadiance*v62bounceIntegral(n.y);"
                    XCTAssertTrue(source.contains(marker))
                    source = source.replacingOccurrences(of: "clothRadiance=mix(float3(dot(clothRadiance,float3(0.2126,0.7152,0.0722))),clothRadiance,0.5);", with: "")
                    let override = mode == "neutral" ? "clothRadiance=float3(dot(clothRadiance,float3(0.2126,0.7152,0.0722)));" : ""
                    source = source.replacingOccurrences(of: marker, with: override + "\n" + marker)
                    m.shaderModifiers?[.surface] = source
                }
            }
            for pose in ["entry", "detail", "orbit"] {
                if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(mode)-\(pose)")
            }
        }
    }

    func testReferenceBroadFillDistribution() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit shared environment distribution")
        let integral = """
        env=float3(0.0);
        for(int j=0;j<256;++j) {
            float u=(float(j)+0.5)/256.0;
            float phi=6.2831853*fract(float(j)*0.61803398875);
            float3 d=tangent*(sqrt(u)*cos(phi))+bitangent*(sqrt(u)*sin(phi))+n*sqrt(1.0-u);
            float3 incoming=float3(v62World(d));
            if(d.y < -0.00001) {
                float3 q=p+d*((0.8-p.y)/d.y);
                if(abs(q.x)<1.27 && abs(q.z)<0.635) {
                    float r2=dot(q.xz-center.xz,q.xz-center.xz);
                    incoming=clothRadiance*clamp(r2/(r2+0.028575*0.028575),0.0,1.0);
                }
            }
            env+=incoming/256.0;
        }
        """
        for mode in ["reference", "matched", "brighter"] {
            let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
            if mode != "reference" {
                materials(s) { m in
                    guard var source = m.shaderModifiers?[.surface] else { XCTFail("Missing ball shader"); return }
                    let world = "return 0.06+1.2*pow(1.0-abs(d.y),2.0);"
                    XCTAssertTrue(source.contains(world))
                    source = source.replacingOccurrences(of: world, with: mode == "matched" ? "return 0.06+0.60*(1.0-abs(d.y));" : "return 0.20+0.60*(1.0-abs(d.y));")
                    let target = "env=float3(v62worldIntegral(n.y))+clothRadiance*v62bounceIntegral(n.y);"
                    XCTAssertTrue(source.contains(target))
                    source = source.replacingOccurrences(of: target, with: integral)
                    m.shaderModifiers?[.surface] = source
                }
            }
            for pose in ["entry", "detail", "orbit"] {
                if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(mode)-\(pose)")
            }
        }
    }

    func testReferenceFiniteIndirectComparison() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit indirect reference")
        let integral = """
        env=float3(0.0);
        for(int j=0;j<256;++j) {
            float u=(float(j)+0.5)/256.0;
            float phi=6.2831853*fract(float(j)*0.61803398875);
            float3 d=tangent*(sqrt(u)*cos(phi))+bitangent*(sqrt(u)*sin(phi))+n*sqrt(1.0-u);
            float3 incoming=float3(v62World(d));
            if(d.y < -0.00001) {
                float3 q=p+d*((0.8-p.y)/d.y);
                if(abs(q.x)<1.27 && abs(q.z)<0.635) {
                    float r2=dot(q.xz-center.xz,q.xz-center.xz);
                    incoming=clothRadiance*clamp(r2/(r2+0.028575*0.028575),0.0,1.0);
                }
            }
            env+=incoming/256.0;
        }
        """
        for finite in [false, true] {
            let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
            if finite {
                materials(s) { m in
                    guard let source = m.shaderModifiers?[.surface] else { XCTFail("Missing ball shader"); return }
                    let target = "env=float3(v62worldIntegral(n.y))+clothRadiance*v62bounceIntegral(n.y);"
                    XCTAssertTrue(source.contains(target))
                    m.shaderModifiers?[.surface] = source.replacingOccurrences(of: target, with: integral)
                }
            }
            for pose in ["entry", "detail", "orbit"] {
                if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(finite ? "finite" : "fitted")-\(pose)")
            }
        }
    }

    func testReferenceClothInputIsolation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit cloth input comparison")
        for mode in ["reference", "emission-only", "explicit-roughness"] {
            let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
            s.tableNode?.enumerateChildNodes { node, _ in
                for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                    var mods = m.shaderModifiers ?? [:]
                    if mode == "emission-only" {
                        mods[.fragment] = "#pragma body\n_output.color.rgb = _surface.emission.rgb;"
                    }
                    if mode == "explicit-roughness" {
                        let transform = m.roughness.contentsTransform
                        print("CLOTH ROUGHNESS", String(describing: m.roughness.contents), transform.m11, transform.m22, m.roughness.intensity)
                        m.setValue(m.roughness, forKey: "referenceRoughness")
                        let surface = mods[.surface] ?? ""
                        mods[.surface] = surface.replacingOccurrences(of: "#pragma arguments", with: "#pragma arguments\ntexture2d<float> referenceRoughness;")
                            .replacingOccurrences(of: "#pragma body", with: """
                            #pragma body
                            constexpr sampler fiberSampler(coord::normalized, address::repeat, filter::linear, mip_filter::linear);
                            _surface.roughness = referenceRoughness.sample(fiberSampler, _surface.diffuseTexcoord * float2(\(transform.m11), \(transform.m22))).r;
                            """)
                        m.lightingModel = .constant
                    }
                    m.shaderModifiers = mods
                }
            }
            for pose in ["entry", "detail", "orbit"] {
                if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(mode)-\(pose)")
            }
        }
    }

    func testReferenceClothBaseCostComparison() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit cloth base comparison")
        for customOnly in [false, true] {
            let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
            if customOnly {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for m in node.geometry?.materials ?? [] where m.name == "TaiNi" { m.lightingModel = .constant }
                }
            }
            for pose in ["entry", "detail", "orbit"] {
                if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(customOnly ? "custom-only" : "native-base")-\(pose)")
            }
        }
    }

    func testReferenceAntialiasingComparison() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit AA comparison")
        for (label, mode) in [("4x", SCNAntialiasingMode.multisampling4X), ("2x", .multisampling2X)] {
            let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
            for pose in ["entry", "detail", "orbit"] {
                if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(label)-\(pose)", antialiasing: mode)
            }
        }
    }

    func testReferenceIdleRenderedFrames() async throws {
        try await captureReferenceSceneViewActivity(mixed: false)
    }

    func testReferenceMixedSceneViewActivity() async throws {
        try await captureReferenceSceneViewActivity(mixed: true)
    }

    func testReferenceDenseMixedSceneViewActivity() async throws {
        try await captureReferenceSceneViewActivity(mixed: true, dense: true, cycles: 15)
    }

    private func captureReferenceSceneViewActivity(mixed: Bool, dense: Bool = false, cycles: Int = 6) async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit presented idle diagnostic")
        let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
        if dense {
            try XCTSkipUnless(ProcessInfo.processInfo.thermalState == .nominal, "Nominal start required for sustained diagnostic")
            for (i, key) in s.allBallNodes.keys.sorted().enumerated() {
                s.showBall(key: key, scenePosition: SCNVector3(-0.6+Float(i/4)*0.4, s.surfaceY+AngleSceneCalculator.ballRadius, -0.3+Float(i%4)*0.2))
            }
        }
        let window = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow))
        let view = SCNView(frame: window.bounds)
        view.scene = s; view.pointOfView = s.cameraNode; view.antialiasingMode = .multisampling4X
        window.addSubview(view)
        let count = ReferenceLockedFrameCount()
        s.contactOcclusion?.didRenderFrame = { count.increment() }
        let coordinator = AngleSceneView.Coordinator(scene: s, cameraMode: .perspective3D, interactionMode: .cameraControl)
        coordinator.scnView = view; coordinator.contentIsAnimating = false
        coordinator.startRenderLoop(); coordinator.requestInteractiveFrames()
        defer { coordinator.stopRenderLoop(); view.isPlaying = false; view.removeFromSuperview() }
        try await Task.sleep(for: .seconds(2))
        let idleStart = count.value
        try await Task.sleep(for: .seconds(2))
        let idleFrames = count.value - idleStart
        let stopped = !view.isPlaying
        coordinator.contentIsAnimating = true; coordinator.requestInteractiveFrames()
        let activeStart = count.value
        try await Task.sleep(for: .seconds(2))
        let activeFrames = count.value - activeStart
        var phases: [[String: Any]] = []
        if mixed {
            for cycle in 0..<cycles {
                coordinator.contentIsAnimating = false
                let idleTime = CACurrentMediaTime(); let beforeIdle = count.value
                try await Task.sleep(for: .seconds(13))
                phases.append(["cycle": cycle, "active": false, "duration": CACurrentMediaTime()-idleTime, "frames": count.value-beforeIdle, "thermal": ProcessInfo.processInfo.thermalState.rawValue])
                if ProcessInfo.processInfo.thermalState.rawValue >= 2 { break }
                coordinator.contentIsAnimating = true; coordinator.requestInteractiveFrames()
                let motionTime = CACurrentMediaTime(); let beforeMotion = count.value
                s.cueBallNode?.runAction(.sequence([.moveBy(x: 0.3, y: 0, z: 0, duration: 3.5), .moveBy(x: -0.3, y: 0, z: 0, duration: 3.5)]), completionHandler: nil)
                try await Task.sleep(for: .seconds(7))
                phases.append(["cycle": cycle, "active": true, "duration": CACurrentMediaTime()-motionTime, "frames": count.value-beforeMotion, "thermal": ProcessInfo.processInfo.thermalState.rawValue])
                if ProcessInfo.processInfo.thermalState.rawValue >= 2 { break }
            }
        }
        let report: [String: Any] = ["recordedAt": Date().timeIntervalSince1970, "idleFramesIn2Seconds": idleFrames, "activeFramesIn2Seconds": activeFrames, "idlePlaybackStopped": stopped, "phases": phases, "dense": dense, "cyclesRequested": cycles, "thermal": ProcessInfo.processInfo.thermalState.rawValue, "note": "SCNView didRender callbacks, not display presentation or watts"]
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted,.sortedKeys]).write(to: directory.appendingPathComponent(dense ? "dense-mixed-scene-view.json" : (mixed ? "mixed-scene-view.json" : "idle-frames.json")))
        if mixed { XCTAssertEqual(phases.count, cycles * 2, "Must finish requested cycles without severe thermal state") }
        XCTAssertTrue(stopped)
        XCTAssertLessThanOrEqual(idleFrames, 3, "Stable scene should not redraw at idle polling rate")
        XCTAssertGreaterThan(activeFrames, 30, "Activity must resume actual rendering")
    }

    func testReferenceIdleWakeAndActions() async throws {
        let s = try scene(mobile: true)
        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
        view.scene = s; view.pointOfView = s.cameraNode
        let window = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow))
        window.addSubview(view)
        let coordinator = AngleSceneView.Coordinator(scene: s, cameraMode: .perspective3D, interactionMode: .cameraControl)
        coordinator.scnView = view; coordinator.contentIsAnimating = false
        view.delegate = coordinator.frameDelegate
        coordinator.frameDelegate.contact = s.contactOcclusion
        coordinator.startRenderLoop(); coordinator.requestInteractiveFrames()
        defer { coordinator.stopRenderLoop(); view.removeFromSuperview() }
        try await Task.sleep(for: .seconds(1.5))
        XCTAssertFalse(view.isPlaying, "Stable table must stop continuous scene playback")
        let rig = try XCTUnwrap(s.cameraRig)
        rig.handleObservationPan(deltaX: 200)
        XCTAssertTrue(rig.hasPendingDamping)
        coordinator.requestInteractiveFrames()
        try await Task.sleep(for: .seconds(0.7))
        if rig.hasPendingDamping { XCTAssertTrue(view.isPlaying, "Damping must not stop at the input grace deadline") }
        try await Task.sleep(for: .seconds(2))
        XCTAssertFalse(rig.hasPendingDamping)
        XCTAssertFalse(view.isPlaying)
        coordinator.contentIsAnimating = true; coordinator.requestInteractiveFrames()
        XCTAssertTrue(view.isPlaying, "Physics activity must wake rendering synchronously")
        coordinator.contentIsAnimating = false
        let actionNode = SCNNode(); s.rootNode.addChildNode(actionNode)
        actionNode.runAction(.moveBy(x: 0.1, y: 0, z: 0, duration: 1.2), completionHandler: nil)
        try await Task.sleep(for: .seconds(0.7))
        XCTAssertTrue(view.isPlaying, "SceneKit actions must finish even without physics playback")
        try await Task.sleep(for: .seconds(1.2))
        XCTAssertEqual(actionNode.position.x, 0.1, accuracy: 0.001)
        XCTAssertFalse(view.isPlaying, "Completed actions must settle back to idle")
    }

    func testFrameRateReadoutDoesNotWakeIdleScene() async throws {
        let original = UserPreferences.shared.renderFrameRate
        defer { UserPreferences.shared.renderFrameRate = original }
        let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
        let window = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow))
        let view = SCNView(frame: window.bounds)
        view.scene = s; view.pointOfView = s.cameraNode; window.addSubview(view)
        let counter = ReferenceLockedFrameCount()
        s.contactOcclusion?.didRenderFrame = { counter.increment() }
        let coordinator = AngleSceneView.Coordinator(scene: s, cameraMode: .perspective3D, interactionMode: .cameraControl)
        coordinator.scnView = view; coordinator.contentIsAnimating = false
        coordinator.installFPSReadout(in: view); coordinator.startRenderLoop(); coordinator.requestInteractiveFrames()
        defer { coordinator.stopRenderLoop(); view.isPlaying = false; view.removeFromSuperview() }
        try await Task.sleep(for: .seconds(2.5))
        let before = counter.value
        try await Task.sleep(for: .seconds(2))
        XCTAssertEqual(counter.value, before, "The FPS readout must not create a feedback redraw loop")
        XCTAssertTrue(view.accessibilityValue?.contains("FPS · 静止") == true)
        coordinator.contentIsAnimating = true
        for selected in RenderFrameRate.allCases where selected.isSelectable {
            UserPreferences.shared.renderFrameRate = selected
            coordinator.requestInteractiveFrames()
            XCTAssertEqual(view.preferredFramesPerSecond,
                AngleSceneView.requestedFPS(maximum: window.screen.maximumFramesPerSecond, selected: selected,
                    active: true, thermal: ProcessInfo.processInfo.thermalState, lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled))
        }
    }

    func testExternalFPSReadoutTracksRendererWithoutWakingIdle() async throws {
        let s = try scene(mobile: true)
        let window = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow))
        let view = SCNView(frame: window.bounds)
        view.scene = s; view.pointOfView = s.cameraNode; window.addSubview(view)
        let coordinator = AngleSceneView.Coordinator(scene: s, cameraMode: .perspective3D, interactionMode: .cameraControl)
        let readout = TableFPSReadoutState()
        coordinator.scnView = view; coordinator.contentIsAnimating = false
        coordinator.fpsReadoutState = readout
        coordinator.installFPSReadout(in: view); coordinator.startRenderLoop(); coordinator.requestInteractiveFrames()
        defer { coordinator.stopRenderLoop(); view.isPlaying = false; view.removeFromSuperview() }
        try await Task.sleep(for: .seconds(2.5))
        XCTAssertEqual(readout.text, "FPS · 静止")
        XCTAssertTrue(coordinator.isDisplayLinkPaused)
        let count = coordinator.displayLinkCallbackCount
        try await Task.sleep(for: .seconds(1.2))
        XCTAssertEqual(coordinator.displayLinkCallbackCount, count)
        coordinator.contentIsAnimating = true; coordinator.requestInteractiveFrames()
        try await Task.sleep(for: .seconds(1.3))
        XCTAssertTrue(readout.text.hasSuffix(" FPS")); XCTAssertNotEqual(readout.text, "— FPS")
        XCTAssertGreaterThan(Int(readout.text.split(separator: " ").first ?? "0") ?? 0, 0)
        coordinator.contentIsAnimating = false
        try await Task.sleep(for: .seconds(2))
        XCTAssertEqual(readout.text, "FPS · 静止")
    }

    func testReferenceFramePacingPolicy() {
        for selected in RenderFrameRate.allCases {
            for maximum in [60, 120] {
                for thermal in [ProcessInfo.ThermalState.nominal, .fair, .serious, .critical] {
                    for lowPower in [false, true] {
                        let limit = thermal == .critical ? 30 : ((thermal == .serious || lowPower) ? 60 : maximum)
                        XCTAssertEqual(AngleSceneView.requestedFPS(maximum: maximum, selected: selected, active: true, thermal: thermal, lowPower: lowPower), min(selected.rawValue, 60, maximum, limit))
                        XCTAssertEqual(AngleSceneView.requestedFPS(maximum: maximum, selected: selected, active: false, thermal: thermal, lowPower: lowPower), 30)
                    }
                }
            }
        }
        XCTAssertEqual(AngleSceneView.requestedFPS(maximum: 120, active: true, thermal: .nominal, lowPower: false), 60)
    }

    func testFrameRatePreferencePersistence() throws {
        let suite = "v62-fps-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        XCTAssertEqual(UserPreferences(defaults: defaults).renderFrameRate, .fps60)
        XCTAssertEqual(RenderFrameRate.allCases, [.fps30, .fps60, .fps120])
        XCTAssertEqual(RenderFrameRate.allCases.filter(\.isSelectable), [.fps30, .fps60])
        defaults.set(120, forKey: "renderFrameRate")
        let upgraded = UserPreferences(defaults: defaults)
        XCTAssertEqual(upgraded.renderFrameRate, .fps60)
        XCTAssertEqual(defaults.integer(forKey: "renderFrameRate"), 120)
        upgraded.renderFrameRate = .fps30
        upgraded.renderFrameRate = .fps120
        XCTAssertEqual(upgraded.renderFrameRate, .fps30)
        XCTAssertEqual(defaults.integer(forKey: "renderFrameRate"), 30)
        for rate in [RenderFrameRate.fps30, .fps60] {
            UserPreferences(defaults: defaults).renderFrameRate = rate
            XCTAssertEqual(UserPreferences(defaults: defaults).renderFrameRate, rate)
        }
        defaults.set(90, forKey: "renderFrameRate")
        XCTAssertEqual(UserPreferences(defaults: defaults).renderFrameRate, .fps60)
    }

    func testReferenceShadowCullingComparison() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit shadow comparison")
        for cull in [false, true] {
            let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
            for (i, key) in s.allBallNodes.keys.sorted().enumerated() {
                guard let node = s.allBallNodes[key] else { continue }
                node.isHidden = false; node.opacity = 1
                node.position = SCNVector3(-0.6+Float(i/4)*0.4,s.surfaceY+AngleSceneCalculator.ballRadius,-0.3+Float(i%4)*0.2)
            }
            if !cull {
                var count = 0
                s.tableNode?.enumerateChildNodes { node, _ in
                    for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                        guard let source = m.shaderModifiers?[.surface], source.contains("if(shadowPossible)") else { continue }
                        var baseline = source.replacingOccurrences(of: "if(shadowPossible)", with: "if(true)")
                        for i in 0..<s.allBallNodes.count {
                            baseline = baseline.replacingOccurrences(of: "if(shadowCandidate\(i))", with: "if(contactBall\(i).w>0.0)")
                        }
                        m.shaderModifiers?[.surface] = baseline
                        count += 1
                    }
                }
                XCTAssertGreaterThan(count, 0)
            }
            for pose in ["entry", "detail", "orbit"] {
                if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(cull ? "culled" : "full")-\(pose)")
            }
        }
    }

    func testReferenceRigDoesNotAccumulateLightsOrShadowCasters() throws {
        let scene = AngleTrainingScene()
        scene.configureDailyClearanceRendering()
        scene.setupScene(mobileRendering: true)
        func assertPanelsOnly(_ target: SCNScene, file: StaticString = #filePath, line: UInt = #line) {
            var nodes: [SCNNode] = []
            target.rootNode.enumerateChildNodes { node, _ in
                if node.light != nil { nodes.append(node) }
            }
            XCTAssertEqual(nodes.count, 2, file: file, line: line)
            for node in nodes {
                XCTAssertEqual(node.name, "S267AreaPanel", file: file, line: line)
                XCTAssertEqual(node.light?.type, .area, file: file, line: line)
                XCTAssertGreaterThan(node.light?.intensity ?? 0, 0, file: file, line: line)
                XCTAssertEqual(node.light?.castsShadow, false, file: file, line: line)
            }
        }
        assertPanelsOnly(scene)
        let original = scene.recipeLightNodes
        let intensities = original.map { $0.light?.intensity }
        MobileReferenceLighting.apply(to: scene)
        XCTAssertEqual(scene.recipeLightNodes, original)
        let mirror = scene.makeTemporaryTopDownRenderShell()
        var copies: [SCNNode: SCNNode] = [:]
        scene.synchronizeTemporaryTopDownScene(mirror, copies: &copies)
        assertPanelsOnly(mirror)
        scene.setupScene(mobileRendering: true)
        assertPanelsOnly(scene)
        XCTAssertTrue(original.allSatisfy { $0.parent == nil })
        XCTAssertEqual(scene.recipeLightNodes.map { $0.light?.intensity }, intensities)
        scene.synchronizeTemporaryTopDownScene(mirror, copies: &copies)
        assertPanelsOnly(mirror)
        XCTAssertTrue(original.allSatisfy { copies[$0] == nil })
        assertPanelsOnly(scene.makeTemporaryTopDownRenderScene())
        let roomStyle = try XCTUnwrap(scene.installedReferenceRoomStyle)
        let probe = try XCTUnwrap(RoomReflectionProbe.prepareBake(scene: scene, style: roomStyle))
        assertPanelsOnly(probe.scene)
    }

    func testLightingRecipeTransitionsReplaceOnlyOwnedLights() throws {
        let scene = AngleTrainingScene()
        let external = SCNNode()
        external.name = "S267AreaPanel"
        let lamp = SCNLight()
        lamp.type = .directional
        lamp.intensity = 123
        lamp.castsShadow = true
        external.light = lamp
        scene.rootNode.addChildNode(external)
        for recipe in [TableRenderRecipe.plainLegacy, .liveReference, .studioLegacy, .legacyMobile,
                       .teachingPlain, .liveReference, .plainLegacy] {
            let prior = scene.recipeLightNodes
            scene.setupScene(recipe: recipe)
            XCTAssertTrue(prior.allSatisfy { $0.parent == nil })
            XCTAssertTrue(external.parent === scene.rootNode)
            XCTAssertTrue(external.light === lamp)
            XCTAssertEqual(lamp.intensity, 123)
            XCTAssertEqual(lamp.type, .directional)
            let lights = scene.rootNode.childNodes.filter { $0 !== external }.compactMap { $0.light }
            XCTAssertEqual(lights.count, scene.recipeLightNodes.count)
            switch recipe {
            case .liveReference, .legacyMobile:
                XCTAssertEqual(lights.map { $0.type }, [.area, .area])
                XCTAssertFalse(lights.contains { $0.castsShadow })
            case .studioLegacy:
                XCTAssertEqual(lights.count, 6)
                XCTAssertEqual(lights.filter { $0.castsShadow }.count, 1)
            case .plainLegacy, .teachingPlain:
                XCTAssertEqual(lights.map { $0.type }, [.ambient, .directional, .directional])
                XCTAssertEqual(lights.map { $0.intensity }, [450, 820, 200])
                XCTAssertEqual(lights.filter { $0.castsShadow }.count, 1)
            }
        }
    }

    func testReferenceLightingIsIdempotent() throws {
        let s = try scene(mobile: true)
        MobileReferenceLighting.apply(to: s)
        func programs() -> [String] {
            var result: [String] = []
            s.rootNode.enumerateChildNodes { node, _ in
                for material in node.geometry?.materials ?? [] {
                    if let source = material.shaderModifiers?[.surface] { result.append(source) }
                }
            }
            return result
        }
        let before = programs()
        XCTAssertFalse(before.isEmpty)
        MobileReferenceLighting.apply(to: s)
        XCTAssertEqual(programs(), before)
        XCTAssertEqual(s.rootNode.childNodes.filter { $0.name == "S267AreaPanel" }.count, 2)
    }

    func testBallAnalyticAreaComparison() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit area comparison")
        for analytic in [false, true] {
            let s = try scene(mobile: true); MobileReferenceLighting.apply(to: s)
            materials(s) { $0.shaderModifiers?[.surface] = MobileReferenceLighting.sampledBallShader }
            if analytic {
                var count = 0
                materials(s) { m in
                    guard var source = m.shaderModifiers?[.surface],
                          let start = source.range(of: "float3 v62PanelDiffuse("),
                          let end = source.range(of: "float v62World(") else { return }
                    source.replaceSubrange(start.lowerBound..<end.lowerBound,
                        with: MobileReferenceLighting.analyticPanelDiffuse + "\n")
                    m.shaderModifiers?[.surface] = source; count += 1
                }
                XCTAssertGreaterThan(count, 0)
            }
            for pose in ["entry", "detail", "orbit"] {
                if pose == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if pose == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(analytic ? "analytic" : "sampled")-\(pose)")
            }
        }
    }

    /// Isolate specular output; deliberately retain diffuse energy and shadows.
    func testBallMatteComparison() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit matte comparison")
        let output = "albedo*(v62PanelDiffuse(p,n)/3.14159265+env)*(1.0-F)+spec;"
        for striped in [false, true] {
            for (variant, strength) in [("current", 1.0), ("satin", 0.35), ("matte", 0.0)] {
                let s = try scene(mobile: true)
                MobileReferenceLighting.apply(to: s)
                if striped {
                    let cue = try XCTUnwrap(s.cueBallNode)
                    let ball = try XCTUnwrap(s.allBallNodes["_9"])
                    ball.position = cue.position; ball.isHidden = false; ball.opacity = 1
                    cue.isHidden = true
                }
                var modified = 0
                materials(s) { m in
                    guard let shader = m.shaderModifiers?[.surface], shader.contains(output) else { return }
                    m.shaderModifiers?[.surface] = shader.replacingOccurrences(of: output,
                        with: "albedo*(v62PanelDiffuse(p,n)/3.14159265+env)*(1.0-F)+\(strength)*spec;")
                    modified += 1
                }
                XCTAssertGreaterThan(modified, 0, "Ball shader replacement must actually apply")
                s.cameraRig?.handleObservationPinch(scale: 2)
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(striped ? "stripe" : "white")-\(variant)")
            }
        }
    }

    func testBallMaterialResponse() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil,"Explicit response comparison")
        for variant in ["baseline","environment-off","low-reflectance","polished-low-reflectance"] {
            let s=try scene(mobile:true);MobileReferenceLighting.apply(to:s)
            let cue=try XCTUnwrap(s.cueBallNode)
            let striped=try XCTUnwrap(s.allBallNodes["_9"])
            striped.position=cue.position;striped.isHidden=false;striped.opacity=1;cue.isHidden=true
            materials(s) { m in
                guard var shader=m.shaderModifiers?[.surface] else { return }
                if variant == "environment-off" {
                    shader=shader.replacingOccurrences(of:"float3 result=float3(v62World(reflected));",with:"float3 result=float3(0.0);")
                        .replacingOccurrences(of:"result=clothRadiance*clamp",with:"result=0.0*clothRadiance*clamp")
                }
                if variant.contains("low-reflectance") {
                    shader=shader.replacingOccurrences(of:"0.04+0.96*pow",with:"0.02+0.98*pow")
                }
                if variant == "polished-low-reflectance" {
                    shader=shader.replacingOccurrences(of:"float roughness=0.24;",with:"float roughness=0.12;")
                }
                m.shaderModifiers?[.surface]=shader
            }
            s.cameraRig?.handleObservationPinch(scale:2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime:1/60) }
            try capture(s,name:variant)
        }
    }

    func testBallDiffuseBalance() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil,"Explicit response comparison")
        for variant in ["baseline","diffuse-fill","diffuse-balance"] {
            let s=try scene(mobile:true);MobileReferenceLighting.apply(to:s)
            let cue=try XCTUnwrap(s.cueBallNode)
            let striped=try XCTUnwrap(s.allBallNodes["_9"])
            striped.position=cue.position;striped.isHidden=false;striped.opacity=1;cue.isHidden=true
            materials(s) { m in
                guard var shader=m.shaderModifiers?[.surface] else { return }
                if variant == "environment-off" {
                    shader=shader.replacingOccurrences(of:"float3 result=float3(v62World(reflected));",with:"float3 result=float3(0.0);")
                        .replacingOccurrences(of:"result=clothRadiance*clamp",with:"result=0.0*clothRadiance*clamp")
                }
                if variant.contains("low-reflectance") {
                    shader=shader.replacingOccurrences(of:"0.04+0.96*pow",with:"0.02+0.98*pow")
                }
                if variant == "polished-low-reflectance" {
                    shader=shader.replacingOccurrences(of:"float roughness=0.24;",with:"float roughness=0.12;")
                }
                if variant == "diffuse-fill" || variant == "diffuse-balance" {
                    shader=shader.replacingOccurrences(of:"env=float3(v62worldIntegral(n.y))+clothRadiance*v62bounceIntegral(n.y);",with:"env=2.0*(float3(v62worldIntegral(n.y))+clothRadiance*v62bounceIntegral(n.y));")
                }
                if variant == "diffuse-balance" {
                    shader=shader.replacingOccurrences(of:"albedo*(v62PanelDiffuse(p,n)/3.14159265+env)",with:"albedo*(0.75*v62PanelDiffuse(p,n)/3.14159265+env)")
                }
                m.shaderModifiers?[.surface]=shader
            }
            s.cameraRig?.handleObservationPinch(scale:2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime:1/60) }
            try capture(s,name:variant)
        }
    }

    func testReferenceWoodRoughness() throws {
        try captureOriginalWoodVariants(specular: false)
    }

    func testReferenceWoodSpecular() throws {
        try captureOriginalWoodVariants(specular: true)
    }

    private func captureOriginalWoodVariants(specular: Bool) throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit original-wood comparison")
        let original=try XCTUnwrap(TableModelLoader.loadTable())
        var originals:[String:SCNMaterial]=[:]
        original.visualNode.enumerateChildNodes { node,_ in
            for m in node.geometry?.materials ?? [] where ["Wood","BlackWood"].contains(m.name ?? "") {
                originals[m.name!]=m
            }
        }
        XCTAssertEqual(originals.count,2)
        let variants = specular ? [("original",1.0),("light",0.65),("medium",0.35),("matte",0.0)] : [("original",0.0),("light",0.08),("medium",0.16)]
        for (label,lift) in variants {
            let s=try scene(mobile:true);MobileReferenceLighting.apply(to:s)
            s.tableNode?.enumerateChildNodes { node,_ in
                guard let geometry=node.geometry else { return }
                geometry.materials=geometry.materials.map { m in
                    guard let source=originals[m.name ?? ""],let copy=source.copy() as? SCNMaterial else { return m }
                    if label != "original" {
                        var modifiers=copy.shaderModifiers ?? [:]
                        let adjustment = specular ? "_surface.specular.rgb *= \(lift);" : "_surface.roughness=clamp(_surface.roughness+\(lift),0.0,1.0);"
                        modifiers[.surface]=(modifiers[.surface] ?? "#pragma body")+"\n"+adjustment
                        if specular {
                            modifiers[.fragment]="#pragma body\n_output.color.rgb=max(float3(0.0),_output.color.rgb-(1.0-\(lift))*_lightingContribution.specular);"
                        }
                        copy.shaderModifiers=modifiers
                    }
                    return copy
                }
            }
            try capture(s,name:"\(label)-entry")
            s.cameraRig?.handleObservationPinch(scale:2)
            s.cameraRig?.handleObservationPan(deltaX:180)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime:1/60) }
            try capture(s,name:"\(label)-orbit")
        }
    }

    func testReferenceResponseAblations() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit material ablations")
        for variant in ["baseline", "ball-environment-off", "cloth-specular-off"] {
            let s=try scene(mobile:true); MobileReferenceLighting.apply(to:s)
            if variant == "ball-environment-off" {
                materials(s) { m in
                    guard let source=m.shaderModifiers?[.surface] else { return }
                    m.shaderModifiers?[.surface]=source.replacingOccurrences(of:"float3 spec=float3(v62World(reflected));",with:"float3 spec=float3(0.0);")
                        .replacingOccurrences(of:"spec=clothRadiance*clamp",with:"spec=0.0*clothRadiance*clamp")
                        .replacingOccurrences(of:"float3 result=float3(v62World(reflected));",with:"float3 result=float3(0.0);")
                        .replacingOccurrences(of:"result=clothRadiance*clamp",with:"result=0.0*clothRadiance*clamp")
                }
            }
            if variant == "cloth-specular-off" {
                s.tableNode?.enumerateChildNodes { node,_ in
                    for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                        if let source=m.shaderModifiers?[.surface] {
                            m.shaderModifiers?[.surface]=source.replacingOccurrences(of:"+S+float3(max",with:"+0.0*S+0.0*float3(max").replacingOccurrences(of:"+0.35*S+0.35*float3(max",with:"+0.0*S+0.0*float3(max")
                        }
                    }
                }
            }
            s.cameraRig?.handleObservationPinch(scale:2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime:1/60) }
            try capture(s,name:variant)
        }
    }

    func testReferenceRuntimeCapture() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit reference runtime capture")
        XCTAssertNotNil(UIImage(data:MobileReferenceLighting.environment))
        let s=try scene(mobile:true); MobileReferenceLighting.apply(to:s)
        for view in ["entry","detail","orbit"] {
            if view == "detail" { s.cameraRig?.handleObservationPinch(scale:2) }
            if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX:180) }
            for _ in 0..<120 { s.cameraRig?.update(deltaTime:1/60) }
            try capture(s,name:"runtime-\(view)")
            let matrix=s.cameraNode.simdWorldTransform
            let rows=(0..<4).map { row in (0..<4).map { column in matrix[column][row] } }
            try JSONSerialization.data(withJSONObject:["rows":rows,"fov":s.cameraNode.camera?.fieldOfView ?? 45,"projectionDirection":s.cameraNode.camera?.projectionDirection.rawValue ?? 0]).write(to:directory.appendingPathComponent("camera-\(view).json"))
        }
    }

    func testReferenceStripedBall() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit striped-ball inspection")
        let s=try scene(mobile:true); MobileReferenceLighting.apply(to:s)
        let cue=try XCTUnwrap(s.cueBallNode)
        let striped=try XCTUnwrap(s.allBallNodes["_9"])
        striped.position=cue.position;striped.isHidden=false;striped.opacity=1
        cue.isHidden=true
        s.cameraRig?.handleObservationPinch(scale:2)
        for _ in 0..<120 { s.cameraRig?.update(deltaTime:1/60) }
        try capture(s,name:"striped-detail")
    }

    func testIntegratedBallLighting() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit ball integral prototype")
        let shader = try String(contentsOf:directory.appendingPathComponent("ball.shader"),encoding:.utf8)
        let s=try scene(mobile:true)
        if FileManager.default.fileExists(atPath:directory.appendingPathComponent("surround.hdr").path) {
            s.rootNode.enumerateChildNodes { n,_ in if n.light != nil { n.light?.intensity=0 } }
            s.lightingEnvironment.contents=directory.appendingPathComponent("surround.hdr");s.lightingEnvironment.intensity=1
            for z in [Float(-0.35),Float(0.35)] {
                let light=SCNLight();light.type = .area;light.areaExtents=SIMD3<Float>(2,0.5,0)
                light.intensity=15000;light.drawsArea=true;light.doubleSided=true;light.attenuationEndDistance=10
                let n=SCNNode();n.light=light;n.position=SCNVector3(0,3,z)
                n.look(at:SCNVector3(0,s.surfaceY,z),up:SCNVector3(0,0,1),localFront:SCNVector3(0,0,-1))
                s.rootNode.addChildNode(n)
            }
        }
        materials(s) { m in
            m.lightingModel = .constant
            m.shaderModifiers = [.surface:shader]
        }
        if FileManager.default.fileExists(atPath:directory.appendingPathComponent("cloth.shader").path) {
            var cloth=try String(contentsOf:directory.appendingPathComponent("cloth.shader"),encoding:.utf8)
            var shadow=""
            for i in 0..<s.allBallNodes.count {
                shadow += """
                if(contactBall\(i).w>0.0) {
                    float3 center=float3(contactBall\(i).x,0.8+contactBall\(i).z,contactBall\(i).y);
                    float3 toCenter=center-p;
                    float t=dot(toCenter,l);
                    float perpendicular2=dot(toCenter,toCenter)-t*t;
                    if(t>0.0 && t*t<r2 && perpendicular2 < 0.028575*0.028575) visibility *= 1.0-min(1.0,contactBall\(i).w/0.85);
                }
                """
            }
            var bounds="bool nearShadow=false;\n"
            for i in 0..<s.allBallNodes.count {
                bounds += """
                if(contactBall\(i).w>0.0) {
                    float bound=0.028575+contactBall\(i).z/max(0.01,2.2-contactBall\(i).z)*(length(contactBall\(i).xy)+1.3);
                    float2 offset=p.xz-contactBall\(i).xy;
                    nearShadow=nearShadow || dot(offset,offset)<bound*bound;
                }
                """
            }
            cloth=cloth.replacingOccurrences(of:"// NEAR_SHADOW",with:bounds)
            cloth=cloth.replacingOccurrences(of:"// SHADOW",with:shadow)
            s.tableNode?.enumerateChildNodes { node,_ in
                for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                    var mods=m.shaderModifiers ?? [:]
                    mods[.surface]=(mods[.surface] ?? "#pragma body")+"\n"+cloth
                    m.lightingModel = .physicallyBased;m.shaderModifiers=mods
                }
            }
        }
        try capture(s,name:"integrated")
    }

    func testIsolatedGraySphereParity() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit parity diagnostic")
        for mode in ["combined", "direct", "environment"] {
            for hdr in [true, false] {
                let s = SCNScene(); s.background.contents = UIColor.black
                let sphere = SCNSphere(radius: 0.25); sphere.segmentCount = 64
                let m = SCNMaterial(); m.lightingModel = .physicallyBased
                m.roughness.contents = Float(1); m.metalness.contents = Float(0)
                m.diffuse.contents = UIColor(white: 0.5, alpha: 1)
                m.specular.contents = UIColor.black
                if ProcessInfo.processInfo.environment["V62_SHOT_DIR"]?.contains("S279") == true {
                    var shader=try String(contentsOf:directory.appendingPathComponent("ball.shader"),encoding:.utf8)
                    if mode == "direct" { shader=shader.replacingOccurrences(of:"float3(v62World(d))/64.0",with:"float3(0.0)") }
                    if mode == "environment" { shader=shader.replacingOccurrences(of:"v62PanelDiffuse(p,n)/3.14159265",with:"float3(0.0)") }
                    m.lightingModel = .constant; m.shaderModifiers = [.surface:shader]
                }
                sphere.materials = [m]
                let ball = SCNNode(geometry: sphere); ball.position = SCNVector3(0,0.25,0); s.rootNode.addChildNode(ball)
                if mode != "direct" {
                    s.lightingEnvironment.contents = directory.appendingPathComponent("surround.hdr")
                    s.lightingEnvironment.intensity = 1
                }
                if mode != "environment" {
                    for z in [Float(-0.35), Float(0.35)] {
                        let light = SCNLight(); light.type = .area; light.areaType = .rectangle
                        light.areaExtents = SIMD3<Float>(2,0.5,0); light.intensity = 15000
                        light.drawsArea = true; light.doubleSided = true; light.attenuationEndDistance = 10
                        let n = SCNNode(); n.light=light; n.position=SCNVector3(0,2.2,z)
                        n.look(at: SCNVector3(0,0,z), up: SCNVector3(0,0,1), localFront: SCNVector3(0,0,-1))
                        s.rootNode.addChildNode(n)
                    }
                }
                let cam=SCNNode(); cam.camera=SCNCamera(); cam.camera?.usesOrthographicProjection=true
                cam.camera?.orthographicScale=0.6; cam.camera?.wantsHDR=hdr
                cam.camera?.wantsExposureAdaptation=false; cam.camera?.exposureOffset = -0.45
                cam.position=SCNVector3(0,1,3); cam.look(at: SCNVector3(0,0.25,0))
                s.rootNode.addChildNode(cam)
                let r=SCNRenderer(device:try XCTUnwrap(MTLCreateSystemDefaultDevice()),options:nil)
                r.scene=s;r.pointOfView=cam;r.autoenablesDefaultLighting=false
                _ = r.snapshot(atTime:0,with:CGSize(width:512,height:512),antialiasingMode:.multisampling4X)
                let image=r.snapshot(atTime:0,with:CGSize(width:512,height:512),antialiasingMode:.multisampling4X)
                try XCTUnwrap(image.pngData()).write(to:directory.appendingPathComponent("app-\(mode)-hdr\(hdr).png"))
            }
        }
    }

    func testS267UnifiedIBLTransfer() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit transfer diagnostic")
        for variant in ["current", "ibl", "ibl-linearBall"] {
            let s = try scene(mobile: true)
            if variant != "current" {
                s.rootNode.enumerateChildNodes { node, _ in
                    if node.light != nil { node.light?.intensity = 0 }
                }
                s.lightingEnvironment.contents = directory.appendingPathComponent("unified.hdr")
                s.lightingEnvironment.intensity = 1
                if variant == "ibl-linearBall" {
                    materials(s) { material in
                        var mods = material.shaderModifiers ?? [:]
                        mods[.fragment] = nil
                        material.shaderModifiers = mods
                    }
                }
            }
            try capture(s, name: variant)
        }
    }

    func testS267NativeAreaTransfer() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit transfer diagnostic")
        for power in [CGFloat(0), 15000, 30000, 60000] {
            let s = try scene(mobile: true)
            if power > 0 {
                s.rootNode.enumerateChildNodes { node, _ in
                    if node.light != nil { node.light?.intensity = 0 }
                }
                materials(s) { material in
                    var mods = material.shaderModifiers ?? [:]; mods[.fragment] = nil
                    material.shaderModifiers = mods
                }
                s.lightingEnvironment.contents = directory.appendingPathComponent("surround.hdr")
                s.lightingEnvironment.intensity = 1
                for z in [Float(-0.35), Float(0.35)] {
                    let light = SCNLight()
                    light.type = .area
                    light.areaType = .rectangle
                    light.areaExtents = SIMD3<Float>(2, 0.5, 0)
                    light.drawsArea = true
                    light.doubleSided = true
                    light.attenuationEndDistance = 10
                    light.intensity = power
                    light.color = UIColor(red: 1, green: 0.985, blue: 0.96, alpha: 1)
                    light.castsShadow = false
                    light.shadowMapSize = CGSize(width: 1024, height: 1024)
                    let node = SCNNode(); node.light = light
                    node.position = SCNVector3(0, 3, z)
                    node.look(at: SCNVector3(0, s.surfaceY, z), up: SCNVector3(0, 0, 1), localFront: SCNVector3(0, 0, -1))
                    XCTAssertLessThan(simd_length(node.simdWorldFront - SIMD3<Float>(0, -1, 0)), 0.001)
                    s.rootNode.addChildNode(node)
                }
            }
            try capture(s, name: "power-\(Int(power))")
        }
    }

    func testVideoReferenceLightFrame() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit video reference diagnostic")
        let url = directory.appendingPathComponent("lightframe.hdr")
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        for variant in ["current", "lightframe"] {
            let s = try scene(mobile: true)
            if variant == "lightframe" { s.lightingEnvironment.contents = url }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(variant)-\(view)")
            }
        }
    }

    func testCurrentClothLightCalibration() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit offline calibration")
        for variant in ["full", "ambient", "directional", "spot", "environment"] {
            let s = try scene(mobile: true)
            s.tableNode?.enumerateChildNodes { node, _ in
                for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                    m.diffuse.contents = UIColor(white: 0.5, alpha: 1)
                    m.multiply.contents = UIColor.white
                    m.normal.contents = nil
                    m.roughness.contents = Float(1)
                    m.metalness.contents = Float(0)
                    m.ambientOcclusion.contents = Float(1)
                    var mods = m.shaderModifiers ?? [:]
                    mods[.surface] = nil; mods[.fragment] = nil
                    m.shaderModifiers = mods
                }
            }
            if variant != "full" {
                if variant != "environment" { s.lightingEnvironment.intensity = 0 }
                s.rootNode.enumerateChildNodes { node, _ in
                    if let light = node.light, light.type.rawValue != variant { light.intensity = 0 }
                }
            }
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: variant)
        }
    }

    func testClothBedNormalIsolation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit geometry diagnostic")
        for variant in ["current", "flatBedNormal"] {
            let s = try scene(mobile: true)
            if variant == "flatBedNormal" {
                var count = 0
                s.tableNode?.enumerateChildNodes { node, _ in
                    let up = node.convertVector(SCNVector3(0, 1, 0), from: s.rootNode)
                    for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                        var modifiers = m.shaderModifiers ?? [:]
                        let source = modifiers[.geometry] ?? "#pragma body"
                        modifiers[.geometry] = source + """

                        float3 diagnosticUp = normalize(float3(\(up.x),\(up.y),\(up.z)));
                        float4 diagnosticWorld = scn_node.modelTransform * _geometry.position;
                        if (abs(diagnosticWorld.y - \(s.surfaceY)) < 0.00002 && dot(normalize(_geometry.normal), diagnosticUp) > 0.95) {
                            _geometry.normal = diagnosticUp;
                        }
                        """
                        m.shaderModifiers = modifiers
                        count += 1
                    }
                }
                XCTAssertGreaterThan(count, 0)
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(variant)-\(view)")
            }
        }
    }

    func testClothAlbedoContrastIsolation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit material diagnostic")
        for variant in ["current", "boundedFiber"] {
            let s = try scene(mobile: true)
            if variant == "boundedFiber" {
                var count = 0
                s.tableNode?.enumerateChildNodes { node, _ in
                    for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                        var modifiers = m.shaderModifiers ?? [:]
                        let source = modifiers[.surface] ?? ""
                        let old = "float clothFiber = clamp(1.0 + 4.0 * (_surface.roughness - 0.8), 0.5, 1.5);"
                        XCTAssertTrue(source.contains(old))
                        modifiers[.surface] = source.replacingOccurrences(of: old, with: "float fiberDeviation = 4.0 * (_surface.roughness - 0.8); float clothFiber = 1.0 + 0.12 * fiberDeviation / (0.12 + abs(fiberDeviation));")
                        m.shaderModifiers = modifiers
                        count += 1
                    }
                }
                XCTAssertGreaterThan(count, 0)
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(variant)-\(view)")
            }
        }
    }

    func testClothFilteringIsolation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit material diagnostic")
        for variant in ["current", "anisotropy8"] {
            let s = try scene(mobile: true)
            var count = 0
            s.tableNode?.enumerateChildNodes { node, _ in
                for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                    for property in [m.normal, m.roughness] {
                        print("CLOTH_FILTER \(variant) anisotropy=\(property.maxAnisotropy) min=\(property.minificationFilter.rawValue) mip=\(property.mipFilter.rawValue)")
                        if variant == "anisotropy8" { property.maxAnisotropy = 8 }
                    }
                    count += 1
                }
            }
            XCTAssertGreaterThan(count, 0)
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(variant)-\(view)")
            }
        }
    }

    func testClothTextureScaleTransfer() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit material diagnostic")
        for variant in ["current", "clothScale2"] {
            let s = try scene(mobile: true)
            do { // Pin both variants so adopting the candidate cannot erase the comparison.
                let textureScale: Float = variant == "clothScale2" ? 2 : 1
                var count = 0
                s.tableNode?.enumerateChildNodes { node, _ in
                    for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                        for property in [m.normal, m.roughness] {
                            XCTAssertNotNil(property.contents)
                            property.contentsTransform = SCNMatrix4MakeScale(textureScale, textureScale, 1)
                            property.wrapS = .repeat
                            property.wrapT = .repeat
                        }
                        count += 1
                    }
                }
                XCTAssertGreaterThan(count, 0)
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(variant)-\(view)")
            }
        }
    }

    func testBlenderWoodRoughnessTransfer() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        for variant in ["current", "woodSoft"] {
            let s = try scene(mobile: true)
            if variant == "woodSoft" {
                var count = 0
                s.tableNode?.enumerateChildNodes { node, _ in
                    for m in node.geometry?.materials ?? [] where ["Wood", "BlackWood"].contains(m.name ?? "") {
                        var modifiers = m.shaderModifiers ?? [:]
                        let source = modifiers[.surface] ?? "#pragma body"
                        XCTAssertTrue(source.contains("#pragma body"))
                        modifiers[.surface] = source.replacingOccurrences(of: "#pragma body", with: """
                        #pragma body
                        float woodY = dot(_surface.diffuse.rgb, float3(0.2126,0.7152,0.0722));
                        _surface.roughness = mix(0.22,0.26,clamp((woodY-0.04068398378472859)/(0.07429590255310332-0.04068398378472859),0.0,1.0));
                        """)
                        m.shaderModifiers = modifiers
                        count += 1
                    }
                }
                XCTAssertEqual(count, 2)
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(variant)-\(view)")
            }
        }
    }

    func testLeatherBoundedTintTransfer() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit material diagnostic")
        let cases: [(String, UIColor, String)] = [
            ("target", PocketLeatherAppearance.targetTint, "8.230530978671244,11.186813922401255,1.5325792484475174"),
            ("first", PocketLeatherAppearance.firstRoleTint, "1.3135267863911544,21.81101806224492,10.883660841251789"),
            ("second", PocketLeatherAppearance.secondRoleTint, "0.6493951726466205,18.2971481216344,35.96047560473092")
        ]
        for (name, tint, gain) in cases {
            for variant in ["current", "texture"] {
                let s = try scene(mobile: true)
                var changed = 0
                s.tableNode?.enumerateChildNodes { node, _ in
                    guard let geometry = node.geometry else { return }
                    geometry.materials = geometry.materials.map { original in
                        guard original.name == "Leather" else { return original }
                        changed += 1
                        let material = PocketLeatherAppearance.material(from: original, tint: tint)
                        if variant == "texture" {
                            var modifiers = material.shaderModifiers ?? [:]
                            modifiers[.surface] = "#pragma body\n_surface.diffuse.rgb = clamp(_surface.diffuse.rgb * float3(\(gain)), 0.0, 1.0);"
                            material.shaderModifiers = modifiers
                        }
                        return material
                    }
                }
                XCTAssertEqual(changed, 1)
                try capture(s, name: "\(name)-\(variant)")
            }
        }
    }

    func testBallLightingOutputs() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for channel in ["current", "ambient", "diffuse", "specular"] {
            let s = try scene(mobile: true)
            if channel != "current" {
                materials(s) { material in
                    var modifiers = material.shaderModifiers ?? [:]
                    modifiers[.fragment] = "#pragma body\n_output.color.rgb = _lightingContribution.\(channel);"
                    material.shaderModifiers = modifiers
                }
            }
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/\(channel)-detail")
        }
    }

    func testClothDetailCameraSequence() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for enabled in [false, true] {
            let s = try scene(mobile: true)
            if !enabled {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                        var modifiers = material.shaderModifiers ?? [:]
                        modifiers[.surface] = modifiers[.surface]?.replacingOccurrences(of: "_surface.diffuse.rgb *= clothFiber;", with: "")
                        material.shaderModifiers = modifiers
                    }
                }
            }
            let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
            renderer.scene = s; renderer.pointOfView = s.cameraNode
            renderer.delegate = s.contactOcclusion; renderer.autoenablesDefaultLighting = false
            let folder = directory.appendingPathComponent(enabled ? "orbit/on" : "orbit/off")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let initial = s.cameraNode.simdWorldTransform
            for frame in 0...90 {
                s.cameraRig?.handleObservationPan(deltaX: 4)
                s.cameraRig?.update(deltaTime: 1/60)
                let shot = renderer.snapshot(atTime: Double(frame)/60, with: CGSize(width: 588, height: 1000), antialiasingMode: .multisampling4X)
                if frame % 3 == 0 {
                    try XCTUnwrap(shot.pngData()).write(to: folder.appendingPathComponent(String(format: "%05d.png", frame)))
                }
            }
            XCTAssertNotEqual(s.cameraNode.simdWorldTransform, initial)
        }
    }

    func testClothAlbedoMicrostructure() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (name, strength) in [("current", 0.0), ("fiber4", 4.0), ("fiber8", 8.0)] {
            let s = try scene(mobile: true)
            s.tableNode?.enumerateChildNodes { node, _ in
                for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                    var modifiers = material.shaderModifiers ?? [:]
                    modifiers[.surface] = (modifiers[.surface] ?? "#pragma body") + "\n_surface.diffuse.rgb *= clamp(1.0 + \(strength) * (_surface.roughness - 0.8), 0.5, 1.5);"
                    material.shaderModifiers = modifiers
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testClothRoughnessSignal() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for mode in ["current", "roughness", "fiber35", "fiber70"] {
            let s = try scene(mobile: true)
            s.tableNode?.enumerateChildNodes { node, _ in
                for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                    var modifiers = material.shaderModifiers ?? [:]
                    if mode == "roughness" {
                        modifiers[.fragment] = """
                        #pragma body
                        _output.color.rgb = float3(_surface.roughness);
                        """
                    } else if mode.hasPrefix("fiber") {
                        let strength = mode == "fiber35" ? 0.35 : 0.70
                        modifiers[.surface] = (modifiers[.surface] ?? "#pragma body") + "\n_surface.diffuse.rgb *= 1.0 + \(strength) * (_surface.roughness - 0.8);"
                    }
                    material.shaderModifiers = modifiers
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(mode)-\(view)")
            }
        }
    }

    func testClothNormalSignal() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for mode in ["current", "zero", "removed"] {
            let s = try scene(mobile: true)
            s.tableNode?.enumerateChildNodes { node, _ in
                for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                    print("CLOTH_NORMAL", mode, String(describing: material.normal.contents), material.normal.mappingChannel, material.normal.contentsTransform)
                    if mode == "zero" { material.normal.intensity = 0 }
                    if mode == "removed" { material.normal.contents = nil }
                    var modifiers = material.shaderModifiers ?? [:]
                    modifiers[.fragment] = """
                    #pragma body
                    _output.color.rgb = normalize(_surface.normal) * 0.5 + 0.5;
                    """
                    material.shaderModifiers = modifiers
                }
            }
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/\(mode)-normal")
        }
    }

    func testConstantTextureElimination() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for enabled in [false, true] {
            let s = try scene(mobile: true)
            if enabled {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] {
                        if ["TaiNi", "Wood", "BlackWood", "Leather"].contains(material.name ?? "") {
                            material.metalness.contents = Float(0)
                        }
                    }
                }
            }
            for view in ["entry", "orbit", "full"] {
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                if view == "full" { s.cameraRig?.handleObservationPinch(scale: 0.5) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name:"compare/\(view)-\(enabled ? "constants" : "textures")")
            }
        }
    }

    func testPocketVolumeOcclusion() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let rows = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: directory.appendingPathComponent("boxes.json"))) as? [[String: Any]])
        XCTAssertEqual(rows.count, 6)
        let s = try scene(mobile: true)
        let table = try XCTUnwrap(s.tableNode)
        let n = 8, width = 64, height = 48, rays = 32
        let cachedTexture = UIImage(contentsOfFile: directory.appendingPathComponent("input-volume.png").path)
        var pixels = [UInt8](repeating: 255, count: width * height)
        var body = "#pragma arguments\ntexture2d<float> pocketVolume;\n#pragma body\nfloat3 p = (scn_frame.inverseViewTransform * float4(_surface.position,1)).xyz;\n"
        for (box, row) in rows.enumerated() {
            let low = try XCTUnwrap(row["min"] as? [Double]).map(Float.init)
            let high = try XCTUnwrap(row["max"] as? [Double]).map(Float.init)
            if cachedTexture == nil {
            for iy in 0..<n { for iz in 0..<n { for ix in 0..<n {
                let origin = SCNVector3(low[0] + (high[0]-low[0])*Float(ix)/7,
                                       low[1] + (high[1]-low[1])*Float(iy)/7,
                                       low[2] + (high[2]-low[2])*Float(iz)/7)
                var hits = 0
                for ray in 0..<rays {
                    let dy = 1 - 2*(Float(ray)+0.5)/Float(rays)
                    let phi = Float(ray)*2.39996323
                    let ring = sqrt(1-dy*dy)
                    let direction = SCNVector3(ring*cos(phi),dy,ring*sin(phi))
                    let end = SCNVector3(origin.x+direction.x*0.25,origin.y+direction.y*0.25,origin.z+direction.z*0.25)
                    if !table.hitTestWithSegment(from: table.convertPosition(origin, from: s.rootNode),
                        to: table.convertPosition(end, from: s.rootNode),
                        options: [SCNHitTestOption.backFaceCulling.rawValue:false,
                                  SCNHitTestOption.searchMode.rawValue:SCNHitTestSearchMode.any.rawValue]).isEmpty { hits += 1 }
                }
                pixels[(box*n+iz)*width + iy*n+ix] = UInt8(round(Float(rays-hits)/Float(rays)*255))
            } } }
            }
            body += """

            if (all(p >= float3(\(low[0]),\(low[1]),\(low[2]))) && all(p <= float3(\(high[0]),\(high[1]),\(high[2])))) {
                float3 q = (p-float3(\(low[0]),\(low[1]),\(low[2]))) / float3(\(high[0]-low[0]),\(high[1]-low[1]),\(high[2]-low[2])) * 7.0;
                float y0 = floor(q.y), y1 = min(7.0,y0+1.0);
                constexpr sampler ps(coord::normalized,address::clamp_to_edge,filter::linear);
                float2 uv0 = float2(y0*8.0+q.x+0.5, \(box*8).0+q.z+0.5)/float2(64,48);
                float2 uv1 = float2(y1*8.0+q.x+0.5, \(box*8).0+q.z+0.5)/float2(64,48);
                _surface.ambientOcclusion = mix(pocketVolume.sample(ps,uv0).r,pocketVolume.sample(ps,uv1).r,fract(q.y));
            }
            """
        }
        let provider = try XCTUnwrap(CGDataProvider(data: Data(pixels.flatMap { [$0,$0,$0,UInt8(255)] }) as CFData))
        let cg = try XCTUnwrap(CGImage(width: width,height: height,bitsPerComponent: 8,bitsPerPixel: 32,bytesPerRow: width*4,
            space: CGColorSpaceCreateDeviceRGB(),bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider,decode: nil,shouldInterpolate: true,intent: .defaultIntent))
        let texture = cachedTexture ?? UIImage(cgImage: cg)
        try XCTUnwrap(texture.pngData()).write(to: directory.appendingPathComponent("pocket-volume.png"))
        var originals: [(SCNMaterial, [SCNShaderModifierEntryPoint: String])] = []
        table.enumerateChildNodes { node,_ in
            for material in node.geometry?.materials ?? [] where material.name == "White" {
                originals.append((material, material.shaderModifiers ?? [:]))
                material.setValue(SCNMaterialProperty(contents: texture),forKey:"pocketVolume")
            }
        }
        s.cameraRig?.handleObservationPinch(scale: 0.5)
        for view in 0..<8 {
            if view > 0 { s.cameraRig?.handleObservationPan(deltaX: 180) }
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            for enabled in [false,true] {
                for (material, original) in originals {
                    var modifiers = original
                    if enabled { modifiers[.surface] = body }
                    material.shaderModifiers = modifiers
                }
                try capture(s,name:"compare/orbit-\(view)-\(enabled ? "on" : "off")")
            }
        }
    }

    func testWhiteConnectedComponents() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let s = try scene(mobile: true)
        var rows: [[String: Any]] = []
        var failure: Error?
        s.tableNode?.enumerateChildNodes { node, _ in
            guard let geometry = node.geometry,
                  let source = geometry.sources(for: .vertex).first,
                  source.usesFloatComponents, source.bytesPerComponent == 4 else { return }
            let sourceIndex = geometry.sources.firstIndex(where: { $0 === source }) ?? 0
            let channel = geometry.geometrySourceChannels?[sourceIndex].intValue ?? 0
            var parent: [Int: Int] = [:]
            func root(_ index: Int) -> Int {
                var current = index
                while let next = parent[current], next != current { current = next }
                return current
            }
            do {
                for (index, element) in geometry.elements.enumerated()
                where geometry.materials[index % geometry.materials.count].name == "White" {
                    for face in try PocketLeatherMesh.decode(element) {
                        let indices = stride(from: channel, to: face.count, by: element.indicesChannelCount).map { Int(face[$0]) }
                        guard let first = indices.first else { continue }
                        for i in indices { if parent[i] == nil { parent[i] = i } }
                        for i in indices { parent[root(i)] = root(first) }
                    }
                }
            } catch { failure = error; return }
            var groups: [Int: [Int]] = [:]
            for i in parent.keys { groups[root(i), default: []].append(i) }
            for indices in groups.values {
                var low = SIMD3<Float>(repeating: .greatestFiniteMagnitude)
                var high = SIMD3<Float>(repeating: -.greatestFiniteMagnitude)
                for i in indices {
                    let point = source.data.withUnsafeBytes { bytes -> SCNVector3 in
                        let start = source.dataOffset + i * source.dataStride
                        return node.convertPosition(SCNVector3(
                            bytes.loadUnaligned(fromByteOffset: start, as: Float.self),
                            bytes.loadUnaligned(fromByteOffset: start + 4, as: Float.self),
                            bytes.loadUnaligned(fromByteOffset: start + 8, as: Float.self)), to: s.rootNode)
                    }
                    low = simd_min(low, SIMD3(point.x, point.y, point.z))
                    high = simd_max(high, SIMD3(point.x, point.y, point.z))
                }
                rows.append(["node": node.name ?? "", "vertices": indices.count,
                             "min": [low.x, low.y, low.z], "max": [high.x, high.y, high.z]])
            }
        }
        if let failure { throw failure }
        XCTAssertFalse(rows.isEmpty)
        let threshold = MobileTableRendering.inlayHeightThreshold
        var inlayCount = 0
        for row in rows {
            let low = try XCTUnwrap(row["min"] as? [Float])
            let high = try XCTUnwrap(row["max"] as? [Float])
            XCTAssertTrue(high[1] < threshold || low[1] > threshold, "White component crosses inlay threshold")
            if low[1] > threshold {
                inlayCount += 1
                XCTAssertEqual(row["vertices"] as? Int, 64)
            }
        }
        XCTAssertEqual(inlayCount, 18)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys])
            .write(to: directory.appendingPathComponent("white-components.json"))
    }

    func testKeyEnvironmentCalibration() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        for (name, environment, key) in [("current", 0.7, 8.0), ("halfLow", 0.35, 8.0), ("halfHigh", 0.35, 80.0), ("lowLow", 0.1, 8.0), ("lowHigh", 0.1, 80.0)] {
            let s = try scene(mobile: true)
            s.lightingEnvironment.intensity = CGFloat(environment)
            s.rootNode.enumerateChildNodes { node, _ in
                if node.light?.castsShadow == true { node.light?.intensity = CGFloat(key) }
            }
            // Diagnostic gray, flat bed only. Restore original material in the visual follow-up.
            s.tableNode?.enumerateChildNodes { node, _ in
                for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                    m.diffuse.contents = UIColor(white: 0.5, alpha: 1)
                    m.multiply.contents = UIColor.white
                    m.normal.contents = nil
                    m.roughness.contents = Float(1)
                    // Preserve geometry alignment; remove material modifiers only.
                    var modifiers = m.shaderModifiers ?? [:]
                    modifiers.removeValue(forKey: .surface)
                    modifiers.removeValue(forKey: .fragment)
                    m.shaderModifiers = modifiers
                }
            }
            try capture(s, name: "compare/\(name)")
        }
    }

    func testTrainingGuidesDoNotCastShadows() throws {
        for training in [false, true] {
            let s = try scene(mobile: true)
            s.setupVisualizationNodes(usesTrainingAssistStyle: training)
            let start = SCNVector3(0,s.surfaceY + 0.028575,0)
            let end = SCNVector3(0.4,start.y,0.2)
            let extra = [s.addLine(from: start,to:end,color:.white),
                         s.addDashedLine(from:start,to:end,color:.white),
                         s.addAimPointMarker(at:start)]
            let names = ["ghostBall","pocketLine","strikeLine","contactDot","angleArc","perpLine"]
            let roots = extra + s.rootNode.childNodes.filter { names.contains($0.name ?? "") }
            XCTAssertEqual(roots.count, 9)
            var geometryCount = 0
            for root in roots {
                func check(_ node: SCNNode) {
                    if node.geometry != nil {
                        geometryCount += 1
                        XCTAssertFalse(node.castsShadow, "Virtual guide casts shadow: \(node.name ?? root.name ?? "segment")")
                    }
                }
                check(root)
                root.enumerateChildNodes { node,_ in check(node) }
            }
            XCTAssertGreaterThan(geometryCount, 10)
            XCTAssertTrue(s.allBallNodes.values.contains { $0.castsShadow })
        }
    }

    func testOffsetKeyCalibration() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let variants: [(String, Float, Float)] = [("current",0,0),("xPlus",1,0),("xMinus",-1,0),("zPlus",0,0.8),("zMinus",0,-0.8)]
        for (name, offsetX, offsetZ) in variants {
          for key in (name == "current" ? [8.0] : [8.0, 80.0]) {
            let s = try scene(mobile: true)
            s.lightingEnvironment.intensity = CGFloat(name == "current" ? 0.7 : 0.35)
            s.rootNode.enumerateChildNodes { node, _ in
                if node.light?.castsShadow == true {
                    node.light?.intensity = CGFloat(key)
                    if name != "current" {
                        node.position = SCNVector3(offsetX, s.surfaceY + 2.2, offsetZ)
                        node.look(at: SCNVector3(0, s.surfaceY, 0))
                        let target = SIMD3<Float>(0,s.surfaceY,0)
                        XCTAssertGreaterThan(simd_dot(node.simdWorldFront, simd_normalize(target-node.simdWorldPosition)), 0.9999)
                    }
                }
            }
            // Diagnostic gray, flat bed only. Restore original material in the visual follow-up.
            s.tableNode?.enumerateChildNodes { node, _ in
                for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                    m.diffuse.contents = UIColor(white: 0.5, alpha: 1)
                    m.multiply.contents = UIColor.white
                    m.normal.contents = nil
                    m.roughness.contents = Float(1)
                    // Preserve geometry alignment; remove material modifiers only.
                    var modifiers = m.shaderModifiers ?? [:]
                    modifiers.removeValue(forKey: .surface)
                    modifiers.removeValue(forKey: .fragment)
                    m.shaderModifiers = modifiers
                }
            }
            try capture(s, name: "compare/\(name)-\(Int(key))")
          }
        }
    }

    func testMatchedOffsetKey() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let variants: [(String, Float, Float, Double)] = [("current",0,0,8),("xPlus",1,0,25.995107651912413),("xMinus",-1,0,11.950917230151703),("zPlus",0,0.8,17.49145539983722),("zMinus",0,-0.8,16.589330463134992)]
        for (name, offsetX, offsetZ, key) in variants {
          for gray in [true, false] {
            let s = try scene(mobile: true)
            s.lightingEnvironment.intensity = CGFloat(name == "current" ? 0.7 : 0.35)
            s.rootNode.enumerateChildNodes { node, _ in
                if node.light?.castsShadow == true {
                    node.light?.intensity = CGFloat(key)
                    if name != "current" {
                        node.position = SCNVector3(offsetX, s.surfaceY + 2.2, offsetZ)
                        node.look(at: SCNVector3(0, s.surfaceY, 0))
                        let target = SIMD3<Float>(0,s.surfaceY,0)
                        XCTAssertGreaterThan(simd_dot(node.simdWorldFront, simd_normalize(target-node.simdWorldPosition)), 0.9999)
                    }
                }
            }
            if gray {
            s.tableNode?.enumerateChildNodes { node, _ in
                for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                    m.diffuse.contents = UIColor(white: 0.5, alpha: 1)
                    m.multiply.contents = UIColor.white
                    m.normal.contents = nil
                    m.roughness.contents = Float(1)
                    // Preserve geometry alignment; remove material modifiers only.
                    var modifiers = m.shaderModifiers ?? [:]
                    modifiers.removeValue(forKey: .surface)
                    modifiers.removeValue(forKey: .fragment)
                    m.shaderModifiers = modifiers
                }
            }
            }
            if gray {
                try capture(s, name: "gray/\(name)")
            } else {
                for view in ["entry", "detail", "orbit"] {
                    if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                    if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                    for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                    try capture(s, name: "compare/\(name)-\(view)")
                }
            }
          }
        }
    }

    func testMatchedKeyEnvironment() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        for (name, environment, key) in [("current", 0.7, 8.0), ("half", 0.35, 16.24344686890314), ("low", 0.1, 22.12959584327318)] {
            for gray in [true, false] {
            let s = try scene(mobile: true)
            s.lightingEnvironment.intensity = CGFloat(environment)
            s.rootNode.enumerateChildNodes { node, _ in
                if node.light?.castsShadow == true { node.light?.intensity = CGFloat(key) }
            }
            if gray {
            s.tableNode?.enumerateChildNodes { node, _ in
                for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                    m.diffuse.contents = UIColor(white: 0.5, alpha: 1)
                    m.multiply.contents = UIColor.white
                    m.normal.contents = nil
                    m.roughness.contents = Float(1)
                    // Preserve geometry alignment; remove material modifiers only.
                    var modifiers = m.shaderModifiers ?? [:]
                    modifiers.removeValue(forKey: .surface)
                    modifiers.removeValue(forKey: .fragment)
                    m.shaderModifiers = modifiers
                }
            }
            }
            if gray {
                try capture(s, name: "gray/\(name)")
            } else {
                for view in ["entry", "detail", "orbit"] {
                    if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                    if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                    for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                    try capture(s, name: "compare/\(name)-\(view)")
                }
            }
            }
        }
    }

    func testOfflineGrayLightCalibration() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        var lights: [[String: Any]] = []
        for mode in ["environment", "key", "all", "material-environment"] {
            let s = try scene(mobile: true)
            s.rootNode.enumerateChildNodes { node, _ in
                if let light = node.light {
                    if mode == "all" {
                        let matrix = node.simdWorldTransform
                        lights.append(["type":light.type.rawValue,"intensity":light.intensity,"castsShadow":light.castsShadow,
                            "worldRows":(0..<4).map { r in (0..<4).map { c in matrix[c][r] } },
                            "inner":light.spotInnerAngle,"outer":light.spotOuterAngle])
                    }
                    if mode == "environment" || mode == "material-environment" || (mode == "key" && !light.castsShadow) { light.intensity = 0 }
                }
                for m in node.geometry?.materials ?? [] {
                    let geo = m.shaderModifiers?[.geometry]
                    m.shaderModifiers = geo.map { [.geometry:$0] } ?? [:]
                    if mode == "material-environment" { continue }
                    m.diffuse.contents = UIColor(white: 0.5, alpha: 1)
                    m.multiply.contents = UIColor.white
                    m.lightingModel = .physicallyBased
                    m.metalness.contents = Float(0)
                    m.roughness.contents = Float(1)
                    m.normal.contents = nil
                    m.ambientOcclusion.contents = Float(1)
                    m.emission.contents = UIColor.black
                }
            }
            if mode == "key" { s.lightingEnvironment.intensity = 0 }
            try capture(s, name: mode)
        }
        try JSONSerialization.data(withJSONObject: lights, options: [.prettyPrinted])
            .write(to: directory.appendingPathComponent("lights.json"))
    }

    func testOfflineGeometryExport() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let s = try scene(mobile: true)
        try capture(s, name: "current")
        let bed = try XCTUnwrap(MobileClothAlignment.measuredBedY(in: s))
        func binding(_ property: SCNMaterialProperty) throws -> [String: Any] {
            let transform = simd_float4x4(property.contentsTransform)
            var result: [String: Any] = ["uvChannel": property.mappingChannel, "intensity": property.intensity,
                "transformRows": (0..<4).map { r in (0..<4).map { c in transform[c][r] } }]
            if let url = property.contents as? URL {
                let parts = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
                let offsetText = try XCTUnwrap(parts.queryItems?.first(where: { $0.name == "offset" })?.value)
                let sizeText = try XCTUnwrap(parts.queryItems?.first(where: { $0.name == "size" })?.value)
                let offset = try XCTUnwrap(UInt64(offsetText))
                let size = try XCTUnwrap(Int(sizeText))
                var base = parts; base.query = nil
                let handle = try FileHandle(forReadingFrom: XCTUnwrap(base.url))
                defer { do { try handle.close() } catch { XCTFail("Texture file close failed: \(error)") } }
                try handle.seek(toOffset: offset)
                let bytes = try XCTUnwrap(handle.read(upToCount: size))
                XCTAssertEqual(bytes.count, size)
                let name = "texture-\(offset).png"
                try bytes.write(to: directory.appendingPathComponent(name))
                result["texture"] = name
            } else if let color = property.contents as? UIColor {
                var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, alpha: CGFloat = 0
                XCTAssertTrue(color.getRed(&r, green: &g, blue: &b, alpha: &alpha))
                result["srgb"] = [r,g,b,alpha]
            } else if let number = property.contents as? NSNumber {
                result["scalar"] = number.doubleValue
            } else if property.contents != nil {
                result["unsupported"] = String(describing: property.contents)
            }
            return result
        }
        var rows: [[String: Any]] = []
        var nodes: [SCNNode] = []
        s.rootNode.enumerateChildNodes { node, _ in nodes.append(node) }
        for node in nodes {
            var parent: SCNNode? = node
            var visible = true
            while let n = parent {
                if n.isHidden || n.opacity == 0 { visible = false }
                parent = n.parent
            }
            guard visible, let g = node.geometry, !g.materials.isEmpty,
                  let si = g.sources.firstIndex(where: { $0.semantic == .vertex }) else { continue }
            let src = g.sources[si]
            XCTAssertTrue(src.usesFloatComponents)
            XCTAssertEqual(src.bytesPerComponent, 4)
            let channel = g.geometrySourceChannels?[si].intValue ?? 0
            let ni = g.sources.firstIndex(where: { $0.semantic == .normal })
            let ti = g.sources.firstIndex(where: { $0.semantic == .texcoord })
            let transform = node.simdWorldTransform
            let normalMatrix = simd_transpose(simd_inverse(simd_float3x3(SIMD3(transform.columns.0.x,transform.columns.0.y,transform.columns.0.z), SIMD3(transform.columns.1.x,transform.columns.1.y,transform.columns.1.z), SIMD3(transform.columns.2.x,transform.columns.2.y,transform.columns.2.z))))
            func vector(sourceIndex: Int, face: [UInt32], base: Int, element: SCNGeometryElement) -> [Float] {
                let source = g.sources[sourceIndex]
                let c = g.geometrySourceChannels?[sourceIndex].intValue ?? 0
                let index = Int(face[base + c])
                XCTAssertTrue(source.usesFloatComponents)
                XCTAssertEqual(source.bytesPerComponent, 4)
                XCTAssertLessThan(index, source.vectorCount)
                return source.data.withUnsafeBytes { bytes in
                    (0..<source.componentsPerVector).map { component in
                        bytes.loadUnaligned(fromByteOffset: source.dataOffset + index * source.dataStride + component * 4, as: Float.self)
                    }
                }
            }
            for (ei, element) in g.elements.enumerated() {
                guard element.primitiveType == .triangles || element.primitiveType == .polygon else { continue }
                let m = g.materials[ei % g.materials.count]
                var vertices: [[Float]] = []
                var faces: [[Int]] = []
                var normals: [[Float]] = []
                var uvs: [[Float]] = []
                for face in try PocketLeatherMesh.decode(element) {
                    var indices: [Int] = []
                    for k in stride(from: channel, to: face.count, by: element.indicesChannelCount) {
                        let i = Int(face[k])
                        XCTAssertLessThan(i, src.vectorCount)
                        let v = src.data.withUnsafeBytes { bytes -> SCNVector3 in
                            let o = src.dataOffset + i * src.dataStride
                            return SCNVector3(bytes.loadUnaligned(fromByteOffset: o, as: Float.self),
                                              bytes.loadUnaligned(fromByteOffset: o + 4, as: Float.self),
                                              bytes.loadUnaligned(fromByteOffset: o + 8, as: Float.self))
                        }
                        var w = node.convertPosition(v, to: s.rootNode)
                        if (m.name == "TaiNi" || m.name == "White"),
                           m.shaderModifiers?[.geometry]?.contains("bedWorld") == true,
                           w.y >= bed - 0.00001, w.y < s.surfaceY - 0.00001 { w.y += s.surfaceY - bed }
                        indices.append(vertices.count)
                        vertices.append([w.x, w.y, w.z])
                        if let ni {
                            let n = vector(sourceIndex: ni, face: face, base: k - channel, element: element)
                            let world = simd_normalize(normalMatrix * SIMD3<Float>(n[0],n[1],n[2]))
                            if world.x.isFinite && world.y.isFinite && world.z.isFinite {
                                normals.append([world.x,world.y,world.z])
                            } else {
                                if !normals.contains(where: { $0.isEmpty }) {
                                    print("OFFLINE_INVALID_NORMAL", node.name ?? "", m.name ?? "", n, simd_determinant(transform))
                                }
                                // Empty entry explicitly marks missing/degenerate data; never serialize NaN as a valid normal.
                                normals.append([])
                            }
                        }
                        if let ti { uvs.append(vector(sourceIndex: ti, face: face, base: k - channel, element: element)) }
                    }
                    faces.append(indices)
                }
                rows.append(["node": node.name ?? "", "material": m.name ?? "", "vertices": vertices, "faces": faces,
                    "normals": normals, "uvs": uvs,
                    "diffuse": try binding(m.diffuse), "multiply": try binding(m.multiply),
                    "normal": try binding(m.normal), "roughness": try binding(m.roughness), "metalness": try binding(m.metalness)])
            }
        }
        let camera = try XCTUnwrap(s.cameraNode.camera)
        let matrix = s.cameraNode.simdWorldTransform
        let data: [String: Any] = ["meshes": rows, "width":1176, "height":2000,
            "cameraWorldRows": (0..<4).map { r in (0..<4).map { c in matrix[c][r] } },
            "fov": camera.fieldOfView, "projectionDirection": camera.projectionDirection.rawValue,
            "near": camera.zNear, "far": camera.zFar, "measuredBedY": bed]
        try JSONSerialization.data(withJSONObject: data).write(to: directory.appendingPathComponent("geometry.json"))
        for node in nodes {
            for m in node.geometry?.materials ?? [] {
                let old = m.shaderModifiers?[.geometry]
                m.shaderModifiers = old.map { [.geometry: $0] } ?? [:]
                m.lightingModel = .constant
                m.emission.contents = UIColor.black
                m.transparent.contents = UIColor.white
                m.transparency = 1
            }
        }
        camera.wantsHDR = false
        camera.exposureOffset = 0
        try capture(s, name: "albedo")
        for node in nodes {
            for m in node.geometry?.materials ?? [] {
                let old = m.shaderModifiers?[.geometry]
                m.shaderModifiers = old.map { [.geometry: $0] } ?? [:]
                m.lightingModel = .constant
                m.diffuse.contents = m.name?.hasPrefix("Lime") == true ? UIColor.red : (m.name == "TaiNi" ? UIColor.green : UIColor.blue)
                m.multiply.contents = UIColor.white
                m.emission.contents = UIColor.black
                m.transparent.contents = UIColor.white
                m.transparency = 1
            }
        }
        camera.wantsHDR = false
        camera.exposureOffset = 0
        try capture(s, name: "silhouette")
    }

    func testCoordinatedMaterialResponse() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        for variant in ["current", "coordinated"] {
            let s = try scene(mobile: true)
            if variant == "coordinated" {
                materials(s) { m in
                    var modifiers = m.shaderModifiers ?? [:]
                    modifiers.removeValue(forKey: .fragment)
                    m.shaderModifiers = modifiers
                }
                var cloth = 0
                var wood = 0
                s.tableNode?.enumerateChildNodes { node, _ in
                    for m in node.geometry?.materials ?? [] {
                        var modifiers = m.shaderModifiers ?? [:]
                        if m.name == "TaiNi" {
                            let source = modifiers[.surface] ?? ""
                            XCTAssertTrue(source.contains("_surface.diffuse.rgb *= clothFiber;"))
                            modifiers[.surface] = source.replacingOccurrences(of: "_surface.diffuse.rgb *= clothFiber;", with: "")
                            cloth += 1
                        }
                        if m.name == "Wood" {
                            modifiers[.surface] = "#pragma body\n_surface.diffuse.rgb *= float3(0.699178671947, 0.766227464030, 0.779455258512);"
                            wood += 1
                        }
                        m.shaderModifiers = modifiers
                    }
                }
                XCTAssertGreaterThan(cloth, 0)
                XCTAssertGreaterThan(wood, 0)
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(variant)-\(view)")
            }
        }
    }

    func testCurrentShadowResolutionIsolation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit shadow diagnostic")
        for variant in ["current", "doubleResolution"] {
            let s = try scene(mobile: true)
            var count = 0
            s.rootNode.enumerateChildNodes { node, _ in
                if let light = node.light, light.castsShadow {
                    if variant == "doubleResolution" {
                        light.shadowMapSize = CGSize(width: light.shadowMapSize.width * 2, height: light.shadowMapSize.height * 2)
                        light.shadowRadius *= 2
                    }
                    count += 1
                }
            }
            XCTAssertEqual(count, 1)
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(variant)-\(view)")
            }
        }
    }

    func testCurrentShadowBiasIsolation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit shadow diagnostic")
        for variant in ["current", "zeroBias"] {
            let s = try scene(mobile: true)
            var count = 0
            s.rootNode.enumerateChildNodes { node, _ in
                if let light = node.light, light.castsShadow {
                    if variant == "zeroBias" { light.shadowBias = 0 }
                    count += 1
                }
            }
            XCTAssertEqual(count, 1)
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(variant)-\(view)")
            }
        }
    }

    func testCurrentShadowSoftnessComparison() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        for radius: CGFloat in [3, 1, 0] {
            let s = try scene(mobile: true)
            var changed = 0
            s.rootNode.enumerateChildNodes { node, _ in
                if let light = node.light, light.castsShadow {
                    light.shadowRadius = radius
                    changed += 1
                }
            }
            XCTAssertEqual(changed, 1)
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "radius\(Int(radius))-\(view)")
            }
        }
    }

    func testCurrentBallContactOcclusionAblation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        for variant in ["current", "withoutBallAO"] {
            let s = try scene(mobile: true)
            if variant == "withoutBallAO" {
                var changed = 0
                s.tableNode?.enumerateChildNodes { node, _ in
                    for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                        var modifiers = m.shaderModifiers ?? [:]
                        let source = modifiers[.surface] ?? ""
                        let token = "_surface.ambientOcclusion = contactVisibility;"
                        XCTAssertTrue(source.contains(token))
                        modifiers[.surface] = source.replacingOccurrences(of: token, with: "_surface.ambientOcclusion = 1.0;")
                        m.shaderModifiers = modifiers
                        changed += 1
                    }
                }
                XCTAssertGreaterThan(changed, 0)
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(variant)-\(view)")
            }
        }
    }

    func testCueZeroMetallicBindingComparison() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        var rows: [[String: Any]] = []
        for variant in ["current", "constant", "repeatCurrent"] {
            let s = try scene(mobile: true)
            s.updateCueStick(cueBallPosition: SCNVector3(-0.45, s.surfaceY + AngleSceneCalculator.ballRadius, 0),
                             aimDirection: SCNVector3(0.8, 0, 0.12))
            var found = Set<String>()
            s.rootNode.enumerateChildNodes { node, _ in
                for m in node.geometry?.materials ?? [] {
                    let name = m.name ?? ""
                    guard ["White_Wood", "PiTou"].contains(name) else { continue }
                    found.insert(name)
                    let before = String(describing: m.metalness.contents)
                    if variant == "constant" { m.metalness.contents = Float(0) }
                    rows.append(["variant": variant, "material": name, "node": node.name ?? "",
                                 "before": before, "after": String(describing: m.metalness.contents),
                                 "intensity": m.metalness.intensity])
                }
            }
            XCTAssertEqual(found, Set(["White_Wood", "PiTou"]))
            try capture(s, name: "\(variant)-entry")
            s.cameraRig?.handleObservationPan(deltaX: 180)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "\(variant)-orbit")
        }
        try JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys])
            .write(to: directory.appendingPathComponent("bindings.json"))
    }

    func testLeatherMaterialBindingAudit() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run")
        let s = try scene(mobile: true)
        var rows: [[String: Any]] = []
        func record(_ phase: String) {
            s.tableNode?.enumerateChildNodes { node, _ in
                for m in node.geometry?.materials ?? [] where m.name == "Leather" {
                    var row: [String: Any] = ["phase": phase, "node": node.name ?? "", "lighting": m.lightingModel.rawValue,
                        "normalIntensity": m.normal.intensity, "roughnessIntensity": m.roughness.intensity,
                        "diffuseIntensity": m.diffuse.intensity, "hidden": node.isHidden,
                        "surfaceShader": m.shaderModifiers?[.surface] ?? ""]
                    for (key, property) in [("diffuse", m.diffuse), ("normal", m.normal), ("roughness", m.roughness)] {
                        row[key + "Type"] = String(describing: type(of: property.contents as Any))
                        row[key + "Content"] = String(describing: property.contents)
                        row[key + "UV"] = property.mappingChannel
                        if let image = property.contents as? UIImage, let cg = image.cgImage {
                            row[key + "Size"] = [cg.width, cg.height]
                        }
                        XCTAssertNotNil(property.contents, "\(phase) \(key)")
                    }
                    rows.append(row)
                }
            }
        }
        record("before")
        let markers = s.addPocketMarkers()
        XCTAssertEqual(markers.count, 6)
        record("after")
        for state in ["original", "target", "roles", "both"] {
            s.clearPocketHighlights()
            if state == "target" { for node in markers { s.highlightPocket(node, highlighted: true) } }
            if state == "roles" { s.setPocketRoles(first: 0, second: 1) }
            if state == "both" { s.setPocketRoles(first: 0, second: 0) }
            try capture(s, name: "compare/\(state)")
        }
        try JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys])
            .write(to: directory.appendingPathComponent("bindings.json"))
    }

    func testSceneLinearHighlightAudit() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit evidence run required")
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let queue = try XCTUnwrap(device.makeCommandQueue())
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        func raw(_ scene: SCNScene, camera: SCNNode, name: String, width: Int = 588, height: Int = 1000) throws -> [UInt16] {
            let renderer = SCNRenderer(device: device, options: nil)
            renderer.scene = scene; renderer.pointOfView = camera; renderer.autoenablesDefaultLighting = false
            if let training = scene as? AngleTrainingScene { renderer.delegate = training.contactOcclusion }
            let cd = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: width, height: height, mipmapped: false)
            cd.usage = [.renderTarget, .shaderRead]; cd.storageMode = .shared
            let color = try XCTUnwrap(device.makeTexture(descriptor: cd))
            let dd = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .depth32Float, width: width, height: height, mipmapped: false)
            dd.usage = .renderTarget; dd.storageMode = .private
            let depth = try XCTUnwrap(device.makeTexture(descriptor: dd))
            for _ in 0..<2 {
                let pass = MTLRenderPassDescriptor()
                pass.colorAttachments[0].texture = color
                pass.colorAttachments[0].loadAction = .clear; pass.colorAttachments[0].storeAction = .store
                pass.depthAttachment.texture = depth; pass.depthAttachment.loadAction = .clear
                pass.depthAttachment.storeAction = .dontCare; pass.depthAttachment.clearDepth = 1
                let command = try XCTUnwrap(queue.makeCommandBuffer())
                renderer.render(atTime: 0, viewport: CGRect(x: 0,y: 0,width: width,height: height), commandBuffer: command, passDescriptor: pass)
                command.commit(); command.waitUntilCompleted()
                XCTAssertEqual(command.status, .completed, String(describing: command.error))
            }
            var values = [UInt16](repeating: 0, count: width*height*4)
            values.withUnsafeMutableBytes { color.getBytes($0.baseAddress!, bytesPerRow: width*8, from: MTLRegionMake2D(0,0,width,height), mipmapLevel: 0) }
            if name == "entry" {
                XCTAssertTrue(values.allSatisfy { Float16(bitPattern: $0).isFinite }, "Current scene must not emit non-finite linear HDR pixels")
            }
            try values.withUnsafeBytes { Data($0) }.write(to: directory.appendingPathComponent(name + ".rgba16f"))
            return values
        }
        for view in ["entry", "detail", "entry-cue", "orbit-cue", "entry-cue-no-flat-normal", "orbit-cue-no-flat-normal"] {
            let s = try scene(mobile: true)
            var cueIDs = Set<ObjectIdentifier>()
            if view.contains("cue") {
                let y = s.surfaceY + AngleSceneCalculator.ballRadius
                s.updateCueStick(cueBallPosition: SCNVector3(-0.45,y,0), aimDirection: SCNVector3(0.8,0,0.12))
                let cue = try XCTUnwrap(s.cueStick)
                cue.rootNode.enumerateChildNodes { node, _ in
                    for m in node.geometry?.materials ?? [] {
                        cueIDs.insert(ObjectIdentifier(m))
                        if view.contains("no-flat-normal"), ["White_Wood", "PiTou"].contains(m.name ?? "") {
                            m.normal.contents = nil
                        }
                    }
                }
                if view.hasPrefix("orbit") {
                    s.cameraRig?.handleObservationPan(deltaX: 180)
                    for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                }
            }
            if view == "detail" {
                s.cameraRig?.handleObservationPinch(scale: 2)
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            }
            try capture(s, name: view + "-display")
            _ = try raw(s, camera: s.cameraNode, name: view)
            var ballIDs = Set<ObjectIdentifier>()
            materials(s) { ballIDs.insert(ObjectIdentifier($0)) }
            // Same geometry/depth, replace only the final color with category IDs.
            // All balls=.1, cloth=.2, wooden rails=.3, other geometry=.4, cue=.5.
            s.rootNode.enumerateChildNodes { node, _ in
                for m in node.geometry?.materials ?? [] {
                    let id: Double = cueIDs.contains(ObjectIdentifier(m)) ? 0.5 : ballIDs.contains(ObjectIdentifier(m)) ? 0.1 : m.name == "TaiNi" ? 0.2 : ["Wood","BlackWood"].contains(m.name ?? "") ? 0.3 : 0.4
                    var shaders = m.shaderModifiers ?? [:]
                    shaders[.fragment] = "#pragma body\n_output.color.rgb = float3(\(id),0,0);"
                    m.shaderModifiers = shaders
                }
            }
            _ = try raw(s, camera: s.cameraNode, name: view + "-ids")
        }
        let calibration = SCNScene()
        let camera = SCNNode(); camera.camera = SCNCamera()
        camera.camera?.wantsHDR = true; camera.camera?.wantsExposureAdaptation = false
        camera.camera?.exposureOffset = -0.45; camera.position = SCNVector3(0,0,5)
        calibration.rootNode.addChildNode(camera)
        let panel = SCNNode(geometry: SCNPlane(width: 10,height: 10)); calibration.rootNode.addChildNode(panel)
        let material = SCNMaterial(); panel.geometry?.firstMaterial = material
        var check: [[String: Double]] = []
        for value in [0.1,0.5,1,4] {
            material.shaderModifiers = [.fragment: "#pragma body\n_output.color.rgb = float3(\(value));"]
            let pixels = try raw(calibration, camera: camera, name: "calibration-\(value)", width: 32, height: 32)
            check.append(["input":value,"rawCenter":Double(Float16(bitPattern: pixels[(16*32+16)*4]))])
        }
        try JSONSerialization.data(withJSONObject: ["width":588,"height":1000,"format":"little-endian RGBA16Float","exposure":-0.45,"calibration":check], options:[.prettyPrinted,.sortedKeys])
            .write(to: directory.appendingPathComponent("metadata.json"))
    }

    func testUnifiedHighlightRolloffDiagnostic() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for variant in ["current", "balls", "all"] {
            let s = try scene(mobile: true)
            if variant != "current" {
                var ballIDs = Set<ObjectIdentifier>()
                materials(s) { m in
                    ballIDs.insert(ObjectIdentifier(m))
                    var shaders = m.shaderModifiers ?? [:]
                    shaders.removeValue(forKey: .fragment)
                    m.shaderModifiers = shaders
                }
                let exposure = try XCTUnwrap(s.cameraNode.camera).exposureOffset
                let ceiling = pow(2.0, -Double(exposure))
                let knee = 0.8
                var seen = Set<ObjectIdentifier>()
                s.rootNode.enumerateChildNodes { node, _ in
                    for m in node.geometry?.materials ?? [] {
                        let id = ObjectIdentifier(m)
                        guard !seen.contains(id), variant == "all" || ballIDs.contains(id) else { continue }
                        seen.insert(id)
                        var shaders = m.shaderModifiers ?? [:]
                        shaders[.fragment] = (shaders[.fragment] ?? "#pragma body") + """

                        float peak = max(_output.color.r, max(_output.color.g, _output.color.b));
                        if (peak > \(knee)) {
                            float mapped = \(knee) + \(ceiling-knee) * (1.0 - exp(-(peak-\(knee))/\(ceiling-knee)));
                            _output.color.rgb *= mapped / peak;
                        }
                        """
                        m.shaderModifiers = shaders
                    }
                }
                XCTAssertFalse(seen.isEmpty)
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(variant)-\(view)")
            }
        }
    }

    func testCurrentCameraToneResponse() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let source = try scene(mobile: true)
        let original = try XCTUnwrap(source.cameraNode.camera)
        let diagnostic = SCNScene()
        let camera = SCNNode()
        camera.camera = original.copy() as? SCNCamera
        camera.camera?.usesOrthographicProjection = true
        camera.camera?.orthographicScale = 1
        camera.position = SCNVector3(0,0,5)
        diagnostic.rootNode.addChildNode(camera)
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = UIColor.white
        let plane = SCNNode(geometry: SCNPlane(width: 4, height: 4))
        plane.geometry?.firstMaterial = material
        diagnostic.rootNode.addChildNode(plane)
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = diagnostic; renderer.pointOfView = camera
        renderer.autoenablesDefaultLighting = false
        var rows: [[String: Any]] = []
        // Isolated calibration fixture only. No training camera, lights or source
        // material is changed. The +1 EV control verifies output-stage exposure.
        for (label, offset, whitePoint) in [("current", original.exposureOffset, original.whitePoint), ("plus1EV", original.exposureOffset + 1, original.whitePoint), ("whitePoint4", original.exposureOffset, CGFloat(4))] {
            camera.camera?.exposureOffset = offset
            camera.camera?.whitePoint = whitePoint
            for (index, value) in [0.0,0.02,0.05,0.1,0.18,0.3,0.5,0.75,1,2,4,8,16].enumerated() {
                material.shaderModifiers = [.fragment: "#pragma body\n_output.color.rgb = float3(\(value));"]
                let image = renderer.snapshot(atTime: 0, with: CGSize(width: 128,height: 128), antialiasingMode: .none)
                let folder = directory.appendingPathComponent(label)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                let name = "\(label)/\(index).png"
                try XCTUnwrap(image.pngData()).write(to: directory.appendingPathComponent(name))
                rows.append(["file": name, "linearInput": value, "exposureOffset": offset])
            }
        }
        try JSONSerialization.data(withJSONObject: ["wantsHDR":original.wantsHDR, "autoExposure":original.wantsExposureAdaptation,
            "whitePoint":original.whitePoint, "averageGray":original.averageGray, "samples":rows], options: [.prettyPrinted,.sortedKeys])
            .write(to: directory.appendingPathComponent("response-inputs.json"))
    }

    func testLocalClothDiffuseBounceDiagnostic() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        func linear(_ x: Double) -> Double { x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
        let cloth = [linear(48.0/255)*linear(0.54), linear(155.0/255)*linear(0.73), linear(32.0/255)*linear(0.54)]
        let luminance = cloth[0]*0.2126 + cloth[1]*0.7152 + cloth[2]*0.0722
        for name in ["current", "neutral", "cloth"] {
            let s = try scene(mobile: true)
            if name != "current" {
                let color = name == "cloth" ? cloth : [Double](repeating: luminance, count: 3)
                materials(s) { m in
                    var modifiers = m.shaderModifiers ?? [:]
                    // Diagnostic infinite-plane diffuse approximation at unit
                    // irradiance. No finite-table or self-shadow visibility yet.
                    // Do not mistake this emission injection for measured GI.
                    modifiers[.surface] = """
                    #pragma body
                    float3 worldNormal = normalize((scn_frame.inverseViewTransform * float4(_surface.normal, 0)).xyz);
                    float groundFacing = 0.5 * (1.0 - worldNormal.y);
                    _surface.emission.rgb += _surface.diffuse.rgb * float3(\(color[0]),\(color[1]),\(color[2])) * groundFacing;
                    """
                    m.shaderModifiers = modifiers
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "\(name)-\(view)")
            }
        }
        try JSONSerialization.data(withJSONObject: ["clothLinearAlbedo": cloth, "neutralLuminance": luminance], options: [.prettyPrinted])
            .write(to: directory.appendingPathComponent("inputs.json"))
    }

    func testCueShaftFinishComparison() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        var audit: [[String: String]] = []
        for (label, floor) in [("current", 0.0), ("soft25", 0.25), ("soft40", 0.4)] {
            let s = try scene(mobile: true)
            let y = s.surfaceY + AngleSceneCalculator.ballRadius
            s.updateCueStick(cueBallPosition: SCNVector3(-0.45,y,0), aimDirection: SCNVector3(0.8,0,0.12))
            let cue = try XCTUnwrap(s.cueStick)
            var count = 0
            cue.rootNode.enumerateChildNodes { node, _ in
                for m in node.geometry?.materials ?? [] {
                    if label == "current" {
                        audit.append(["name": m.name ?? "", "lighting": m.lightingModel.rawValue,
                                      "roughness": String(describing: m.roughness.contents),
                                      "albedo": String(describing: m.diffuse.contents)])
                    }
                    if m.name == "White_Wood" {
                        count += 1
                        if floor > 0 {
                            var modifiers = m.shaderModifiers ?? [:]
                            modifiers[.surface] = (modifiers[.surface] ?? "#pragma body") + "\n_surface.roughness = \(floor) + \(1-floor) * _surface.roughness;"
                            m.shaderModifiers = modifiers
                        }
                    }
                }
            }
            XCTAssertGreaterThan(count, 0)
            try capture(s, name: "\(label)-entry")
            s.cameraRig?.handleObservationPan(deltaX: 180)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "\(label)-orbit")
        }
        try JSONSerialization.data(withJSONObject: audit, options: [.prettyPrinted, .sortedKeys])
            .write(to: directory.appendingPathComponent("cue-materials.json"))
    }

    func testOriginalClothConstantAlbedo() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let legacy = try scene(mobile: false)
        var originalAlbedo: Any?
        legacy.tableNode?.enumerateChildNodes { node, _ in
            for m in node.geometry?.materials ?? [] where m.name == "TaiNi" { originalAlbedo = m.diffuse.contents }
        }
        let sourceAlbedo = try XCTUnwrap(originalAlbedo)
        for constant in [false, true] {
            let s = try scene(mobile: true)
            if !constant {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                        m.diffuse.contents = sourceAlbedo
                    }
                }
            }
            try capture(s, name: constant ? "constant" : "texture")
        }
    }

    func testMobileSixPocketRolePalette() throws {
        let s = try scene(mobile: true)
        let markers = s.addPocketMarkers().compactMap { $0 as? PocketLeatherMarker }
        XCTAssertNil(s.pocketLeatherFailure)
        XCTAssertEqual(markers.count, 6)
        let other = try scene(mobile: true)
        let isolated = other.addPocketMarkers().compactMap { $0 as? PocketLeatherMarker }
        for index in 0..<6 {
            s.clearPocketHighlights()
            s.setPocketHighlight(markers[index], style: .selected)
            XCTAssertEqual(markers.filter { $0.style == .target }.map(\.pocketIndex), [index])
            s.setPocketRoles(first: index, second: (index + 1) % 6)
            XCTAssertEqual(markers.filter { $0.style == .firstRole }.map(\.pocketIndex), [index])
            XCTAssertEqual(markers.filter { $0.style == .secondRole }.map(\.pocketIndex), [(index + 1) % 6])
            s.setPocketRoles(first: index, second: index)
            XCTAssertEqual(markers.filter { $0.style == .bothRoles }.map(\.pocketIndex), [index])
            XCTAssertEqual(markers.filter { $0.style == .original }.count, 5)
            XCTAssertTrue(markers.allSatisfy { $0.childNodes.filter { !$0.isHidden }.count == 1 })
            XCTAssertTrue(isolated.allSatisfy { $0.style == .original })
        }
        // Diagnostic contact sheets: show every physical region in each style.
        // The top-down view is an existing camera mode, not a new product camera.
        // These snapshots do not establish actual-page or phone performance acceptance.
        for mode in ["perspective", "top-down"] {
            if mode == "top-down" { s.setCameraMode(.topDown2DRotated, animated: false) }
            for style in PocketLeatherMarker.Style.allCases {
                for marker in markers { marker.show(style) }
                try capture(s, name: "\(mode)/\(style)")
            }
        }
        s.clearPocketHighlights()
        XCTAssertTrue(markers.allSatisfy { $0.style == .original })
        XCTAssertTrue(zip(markers, s.addPocketMarkers()).allSatisfy { $0 === $1 })
    }

    func testPocketMaterialIdentity() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for variant in ["current", "White", "WeiBian", "Leather"] {
            let s = try scene(mobile: true)
            s.tableNode?.enumerateChildNodes { node, _ in
                for material in node.geometry?.materials ?? [] where material.name == variant {
                    var modifiers = material.shaderModifiers ?? [:]
                    modifiers[.fragment] = "#pragma body\n_output.color.rgb = float3(1,0,1);"
                    material.shaderModifiers = modifiers
                }
            }
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/\(variant)")
        }
    }

    func testClothGrazingResponse() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (name, strength) in [("current", 0.0), ("soft-sheen", 0.35), ("strong-sheen", 0.7)] {
            let s = try scene(mobile: true)
            s.tableNode?.enumerateChildNodes { node, _ in
                for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                    var modifiers = material.shaderModifiers ?? [:]
                    modifiers[.surface] = (modifiers[.surface] ?? "#pragma body") + """

                    float fiberFacing = clamp(dot(normalize(_surface.normal), normalize(_surface.view)), 0.0, 1.0);
                    _surface.diffuse.rgb *= 1.0 + \(strength) * pow(1.0 - fiberFacing, 5.0);
                    """
                    material.shaderModifiers = modifiers
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testClothIlluminationRebalance() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for variant in ["current", "lower-environment", "cloth-rebalanced"] {
            let s = try scene(mobile: true)
            if variant != "current" { s.lightingEnvironment.intensity = 0.35 }
            if variant == "cloth-rebalanced" {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                        var modifiers = material.shaderModifiers ?? [:]
                        modifiers[.surface] = (modifiers[.surface] ?? "#pragma body") + "\n_surface.diffuse.rgb *= 1.3;"
                        material.shaderModifiers = modifiers
                    }
                }
            }
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(variant)-\(view)")
            }
        }
    }

    func testDiffuseIlluminationRange() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (name, intensity) in [("current", 0.7), ("half-environment", 0.35), ("low-environment", 0.2)] {
            let s = try scene(mobile: true)
            s.lightingEnvironment.intensity = intensity
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/\(name)")
        }
    }

    func testBallReflectionIsolation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for variant in ["current", "black-diffuse", "rough"] {
            let s = try scene(mobile: true)
            materials(s) { material in
                if variant == "black-diffuse" {
                    var modifiers = material.shaderModifiers ?? [:]
                    modifiers[.surface] = "#pragma body\n_surface.diffuse.rgb = float3(0);"
                    material.shaderModifiers = modifiers
                }
                if variant == "rough" { material.roughness.contents = Float(1) }
            }
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/\(variant)")
        }
    }

    func testCurrentKeyFillDistribution() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        // S105: isolate direct light distribution on the current S95 assets.
        // Environment, materials, exposure, transforms and camera stay fixed.
        for (name, fill, key) in [("current", 200.0, 8.0), ("no-fill", 0.0, 8.0),
                                   ("key24", 0.0, 24.0), ("key48", 0.0, 48.0)] {
            let s = try scene(mobile: true)
            var keys = 0
            var fills = 0
            s.rootNode.enumerateChildNodes { node, _ in
                guard let light = node.light else { return }
                if light.castsShadow {
                    light.intensity = CGFloat(key)
                    keys += 1
                } else if light.type == .directional {
                    light.intensity = CGFloat(fill)
                    fills += 1
                }
            }
            XCTAssertEqual(keys, 1)
            XCTAssertEqual(fills, 1)
            for view in ["entry", "detail", "orbit"] {
                if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(name)-\(view)")
            }
        }
    }

    func testDirectEnvironmentBalance() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (name, environment, key) in [("current", 0.7, 8.0), ("balanced", 0.35, 16.0), ("direct", 0.2, 24.0)] {
            let s = try scene(mobile: true)
            s.lightingEnvironment.intensity = environment
            s.rootNode.enumerateChildNodes { node, _ in
                if node.light?.castsShadow == true { node.light?.intensity = CGFloat(key) }
            }
            try capture(s, name: "compare/\(name)-page")
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/\(name)-detail")
        }
    }

    func testLightContributionIsolation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for variant in ["current", "no-fill", "no-ambient", "no-environment"] {
            let s = try scene(mobile: true)
            if variant == "no-environment" { s.lightingEnvironment.intensity = 0 }
            s.rootNode.enumerateChildNodes { node, _ in
                guard let light = node.light else { return }
                if variant == "no-fill", light.type == .directional, !light.castsShadow { light.intensity = 0 }
                if variant == "no-ambient", light.type == .ambient { light.intensity = 0 }
            }
            try capture(s, name: "compare/\(variant)-page")
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/\(variant)-detail")
        }
    }

    func testStaticRailOcclusionViews() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for enabled in [false, true] {
            let s = try scene(mobile: true)
            if !enabled {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                        var modifiers = material.shaderModifiers ?? [:]
                        modifiers[.surface] = modifiers[.surface]?.replacingOccurrences(
                            of: "_surface.ambientOcclusion *= bakedRailAO.sample(railSampler, railUV).r;", with: "")
                        material.shaderModifiers = modifiers
                    }
                }
            }
            for view in ["entry", "orbit", "full"] {
                if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                if view == "full" { s.cameraRig?.handleObservationPinch(scale: 0.5) }
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "compare/\(view)-\(enabled ? "on" : "off")")
            }
        }
    }

    func testCoplanarMarkDepthSeparation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for separate in [false, true] {
            let s = try scene(mobile: true)
            let bedY = try XCTUnwrap(MobileClothAlignment.measuredBedY(in: s))
            if separate {
                s.tableNode?.enumerateChildNodes { node, _ in
                    let offset = node.convertVector(SCNVector3(0, 0.00005, 0), from: s.rootNode)
                    for material in node.geometry?.materials ?? [] where material.name == "White" {
                        var modifiers = material.shaderModifiers ?? [:]
                        guard var geometry = modifiers[.geometry] else { continue }
                        geometry += "\nif (abs(bedWorld.y - \(bedY)) < 0.000001) { _geometry.position.xyz += float3(\(offset.x), \(offset.y), \(offset.z)); }"
                        modifiers[.geometry] = geometry
                        material.shaderModifiers = modifiers
                    }
                }
            }
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "compare/mark-\(separate ? "separated" : "coplanar")")
        }
    }

    func testBallDiffuseRange() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for (index, scale) in [Float(1), 0.8, 0.6].enumerated() {
            let s = try scene(mobile: true)
            materials(s) { material in
                material.shaderModifiers = [.surface: "#pragma body\n_surface.diffuse.rgb *= \(scale);"]
            }
            s.cameraRig?.handleObservationPinch(scale: 2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
            try capture(s, name: "albedo/A\(index)")
        }
    }

    func testClothCalibrationPreservesMeshAndLegacy() throws {
        let baseline = try scene()
        let candidate = try scene(mobile: true)
        XCTAssertEqual(try XCTUnwrap(MobileClothAlignment.measuredBedY(in: candidate)),
                       0.794737637, accuracy: 0.00001)
        func geometryNodes(_ s: AngleTrainingScene) -> [SCNNode] {
            var result: [SCNNode] = []
            s.tableNode?.enumerateChildNodes { node, _ in
                if node.geometry != nil { result.append(node) }
            }
            return result
        }
        let a = geometryNodes(baseline), b = geometryNodes(candidate)
        XCTAssertEqual(a.count, b.count)
        var clothCount = 0, whiteCount = 0
        for (old, new) in zip(a, b) {
            XCTAssertTrue(SCNMatrix4EqualToMatrix4(old.transform, new.transform))
            let x = try XCTUnwrap(old.geometry), y = try XCTUnwrap(new.geometry)
            XCTAssertEqual(x.sources.map(\.data), y.sources.map(\.data), "Vertex, normal and UV buffers")
            XCTAssertEqual(x.elements.map(\.data), y.elements.map(\.data), "Topology")
            for (before, after) in zip(x.materials, y.materials) {
                XCTAssertFalse(before === after)
                if after.name == "TaiNi" || after.name == "White" {
                    XCTAssertNil(before.shaderModifiers?[.geometry])
                    XCTAssertNotNil(after.shaderModifiers?[.geometry])
                    if after.name == "TaiNi" { clothCount += 1 } else { whiteCount += 1 }
                } else {
                    XCTAssertEqual(before.shaderModifiers?[.geometry], after.shaderModifiers?[.geometry])
                }
            }
        }
        XCTAssertGreaterThan(clothCount, 0)
        XCTAssertGreaterThan(whiteCount, 0)
        XCTAssertEqual(baseline.surfaceY, candidate.surfaceY)
    }

    func testOverheadKeyLight() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        try renderOverhead(intensities: [820,1600,2400], folder: "overhead")
    }

    func testOverheadKeyLightRefinement() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        try renderOverhead(intensities: [20,40,80], folder: "overhead-refined")
    }

    private func renderOverhead(intensities: [CGFloat], folder: String) throws {
        for (variant,intensity) in intensities.enumerated() {
            let s = try scene(mobile:true)
            s.rootNode.enumerateChildNodes { node,_ in
                guard let light=node.light,light.castsShadow else { return }
                light.type = .spot
                node.position = SCNVector3(0,s.surfaceY+2.2,0)
                node.eulerAngles = SCNVector3(-Float.pi/2,0,0)
                light.spotInnerAngle = 60
                light.spotOuterAngle = 95
                light.attenuationStartDistance = 0
                light.attenuationEndDistance = 10
                light.attenuationFalloffExponent = 2
                light.zNear = 0.5
                light.zFar = 6
                light.intensity = intensity
            }
            try capture(s,name:"\(folder)/K\(variant)")
        }
    }

    func testCandidateColorAndViewMatrix() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for mobile in [false,true] {
            let s=try scene(mobile:mobile)
            let y=s.surfaceY+AngleSceneCalculator.ballRadius
            for (i,number) in [1,3,6,8,9,14].enumerated() {
                let ball=try XCTUnwrap(s.allBallNodes["_\(number)"])
                ball.isHidden=false
                ball.position=SCNVector3(Float(i/3)*0.4+0.15,y,Float(i%3)*0.22-0.22)
            }
            let rig=try XCTUnwrap(s.cameraRig)
            for (index,scale) in [Float(1),2,0.25].enumerated() {
                if index>0 { rig.handleObservationPinch(scale:scale) }
                for _ in 0..<120 { rig.update(deltaTime:1/60) }
                try capture(s,name:"candidate/\(mobile ? "mobile" : "baseline")-view\(index)")
            }
        }
    }

    /// Static contact cases. This does not substitute for an in-app rolling replay.
    /// S98 static visual oracle; 256 rays per fragment is NOT a mobile proposal.
    func testStaticBallMutualOcclusion() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let radius = AngleSceneCalculator.ballRadius
        for gap: Float in [0.002, 0.15] {
            for enabled in [false, true] {
                let s = try scene(mobile: true)
                let y = s.surfaceY + radius
                s.applyBallLayout(cueBallPosition: SCNVector3(-0.45, y, 0), targetBallNumber: 3,
                                  targetPosition: SCNVector3(-0.45, y, 2 * radius + gap))
                s.setCueBallHomeOrientation(simd_quatf(angle: 0, axis: SIMD3<Float>(0, 1, 0)))
                let cue = try XCTUnwrap(s.cueBallNode)
                let target = try XCTUnwrap(s.allBallNodes["_3"])
                XCTAssertGreaterThanOrEqual(simd_distance(cue.simdWorldPosition, target.simdWorldPosition), 2 * radius)
                if enabled {
                    for (receiver, occluder) in [(cue, target), (target, cue)] {
                        let center = occluder.worldPosition
                        let shader = """
                        #pragma body
                        float3 p = (scn_frame.inverseViewTransform * float4(_surface.position, 1.0)).xyz;
                        float3 n = normalize((scn_frame.inverseViewTransform * float4(_surface.normal, 0.0)).xyz);
                        float3 axis = abs(n.y) < 0.99 ? float3(0,1,0) : float3(1,0,0);
                        float3 tangent = normalize(cross(axis,n));
                        float3 bitangent = cross(n,tangent);
                        float3 delta = float3(\(center.x),\(center.y),\(center.z)) - p;
                        float c = dot(delta,delta) - \(radius * radius);
                        float3 samples[256] = {float3(0.044194174,0.000000000,0.999022960),
                        float3(-0.056443047,0.051706455,0.997066008),
                        float3(0.008639513,-0.098442795,0.995105208),
                        float3(0.071142805,0.092793191,0.993140536),
                        float3(-0.130555797,-0.023093482,0.991171970),
                        float3(0.123673848,-0.078671179,0.989199487),
                        float3(-0.041366482,0.153881250,0.987223062),
                        float3(-0.078890367,-0.151898601,0.985242673),
                        float3(0.171160540,0.062507555,0.983258295),
                        float3(-0.178064022,0.073502240,0.981269904),
                        float3(0.085838625,-0.183432155,0.979277476),
                        float3(0.063432560,0.202232998,0.977280986),
                        float3(-0.191186473,-0.110796469,0.975280408),
                        float3(0.224283496,-0.049308097,0.973275719),
                        float3(-0.136876726,0.194693058,0.971266892),
                        float3(-0.031621693,-0.244022424,0.969253901),
                        float3(0.194126181,0.163609751,0.967236721),
                        float3(-0.261232989,0.010802804,0.965215326),
                        float3(0.190549412,-0.189622115,0.963189688),
                        float3(-0.012748494,0.275697934,0.961159781),
                        float3(-0.181308377,-0.217268031,0.959125578),
                        float3(0.287212489,0.038644034,0.957087052),
                        float3(-0.243354561,0.169319765,0.955044174),
                        float3(0.066498463,-0.295592336,0.952996918),
                        float3(0.153807486,0.268414572,0.950945253),
                        float3(-0.300678919,-0.095924776,0.948889153),
                        float3(0.292071305,-0.134944351,0.946828588),
                        float3(-0.126532587,0.302343148,0.944763529),
                        float3(-0.112927546,-0.313967346,0.942693946),
                        float3(0.300488080,0.157928113,0.940619809),
                        float3(-0.333766650,0.087979818,0.938541089),
                        float3(0.189715267,-0.295050830,0.936457754),
                        float3(0.060349547,0.351156742,0.934369774),
                        float3(-0.286003904,-0.221497499,0.932277118),
                        float3(0.365850965,-0.030310005,0.930179754),
                        float3(-0.252880136,0.273356017,0.928077650),
                        float3(0.001842014,-0.377590694,0.925970774),
                        float3(0.257152473,0.283473069,0.923859094),
                        float3(-0.386147433,-0.035788057,0.921742575),
                        float3(0.312893654,-0.237475128,0.919621186),
                        float3(-0.071190284,0.391324761,0.917494891),
                        float3(-0.214441970,-0.340769741,0.915363657),
                        float3(0.392960067,0.107694063,0.913227450),
                        float3(-0.366742761,0.188206330,0.911086234),
                        float3(0.144930838,-0.390926051,0.908939973),
                        float3(0.158955734,0.390470805,0.906788633),
                        float3(-0.385131962,-0.182521224,0.904632177),
                        float3(0.411631651,-0.126910437,0.902470567),
                        float3(-0.220078265,0.375524543,0.900303768),
                        float3(-0.092321620,-0.429925684,0.898131741),
                        float3(0.362088678,0.257210836,0.895954449),
                        float3(-0.445078681,0.055469299,0.893771853),
                        float3(0.293527131,-0.344847718,0.891583914),
                        float3(0.016659950,0.456844417,0.889390592),
                        float3(-0.323863479,-0.328638209,0.887191848),
                        float3(0.465007065,0.023776124,0.884987641),
                        float3(-0.362161557,0.299235913,0.882777931),
                        float3(0.065487661,-0.469383363,0.880562675),
                        float3(0.271102445,0.393724636,0.878341833),
                        float3(-0.469824511,-0.108105522,0.876115361),
                        float3(0.422968375,-0.239636973,0.873883216),
                        float3(-0.151245949,0.466217801,0.871645355),
                        float3(-0.205048547,-0.449550574,0.869401734),
                        float3(0.458487934,0.194513983,0.867152308),
                        float3(-0.473149192,0.167579734,0.864897031),
                        float3(0.237507008,-0.446598025,0.862635859),
                        float3(0.127504668,0.493465485,0.860368744),
                        float3(-0.430550281,-0.279818388,0.858095639),
                        float3(0.510226960,-0.085126813,0.855816496),
                        float3(-0.321041162,0.410386339,0.853531268),
                        float3(-0.040776455,-0.523190124,0.851239904),
                        float3(0.386187259,0.360771778,0.848942357),
                        float3(-0.532142995,-0.005192067,0.846638574),
                        float3(0.398613820,-0.358073174,0.844328505),
                        float3(-0.052403360,0.536907360,0.842012099),
                        float3(-0.326202586,-0.434181699,0.839689303),
                        float3(0.537340743,0.100464180,0.837360063),
                        float3(-0.467104279,0.290771332,0.835024326),
                        float3(0.148966820,-0.533338084,0.832682037),
                        float3(0.252011194,0.497028403,0.830333141),
                        float3(-0.524833093,-0.197492656,0.827977581),
                        float3(0.523622283,-0.210188200,0.825615301),
                        float3(-0.245615805,0.511799278,0.823246242),
                        float3(-0.165600602,-0.546578737,0.820870346),
                        float3(0.494250626,0.292906886,0.818487553),
                        float3(-0.565618226,0.118576548,0.816097804),
                        float3(0.338936837,-0.472241936,0.813701035),
                        float3(0.069471490,0.580491677,0.811297187),
                        float3(-0.445868797,-0.383280760,0.808886194),
                        float3(0.590983063,-0.018665310,0.806467994),
                        float3(-0.425521762,0.415267209,0.804042521),
                        float3(0.033440774,-0.596911710,0.801609709),
                        float3(0.380612838,0.465254761,0.799169491),
                        float3(-0.598134314,-0.086427524,0.796721799),
                        float3(0.502090210,-0.342119930,0.794266564),
                        float3(-0.139861187,0.594546654,0.791803716),
                        float3(-0.300039867,-0.535657730,0.789333184),
                        float3(0.586084968,0.193297143,0.786854895),
                        float3(-0.565609598,0.254659394,0.784368775),
                        float3(0.246283698,-0.572726999,0.781874750),
                        float3(0.206298522,0.591624074,0.779372745),
                        float3(-0.554492682,-0.298365951,0.776862681),
                        float3(0.613408522,-0.155308115,0.774344481),
                        float3(-0.349089746,0.531444470,0.771818065),
                        float3(-0.102067201,-0.630702316,0.769283352),
                        float3(0.503687298,0.398005630,0.766740259),
                        float3(-0.643279492,0.046980000,0.764188704),
                        float3(0.444672821,-0.471368176,0.761628600),
                        float3(-0.009527278,0.650951116,0.759059863),
                        float3(-0.434675415,-0.488663134,0.756482402),
                        float3(0.653567367,0.067009865,0.753896130),
                        float3(-0.529564828,0.393837489,0.751300955),
                        float3(0.125008053,-0.651019287,0.748696784),
                        float3(0.349121545,0.566986351,0.746083524),
                        float3(-0.643240208,-0.183050977,0.743461078),
                        float3(0.600559947,-0.300831556,0.740829349),
                        float3(-0.240660522,0.630206822,0.738188238),
                        float3(-0.249306157,-0.629945089,0.735537643),
                        float3(0.611939890,0.297355336,0.732877462),
                        float3(-0.654831711,0.194916148,0.730207590),
                        float3(0.352654905,-0.588504582,0.727527920),
                        float3(0.138061710,0.674943212,0.724838344),
                        float3(-0.560010438,-0.406083654,0.722138751),
                        float3(0.690039195,-0.079169342,0.719429027),
                        float3(-0.457175051,0.526610955,0.716709059),
                        float3(-0.018688540,-0.699917933,0.713978729),
                        float3(0.488502791,0.505475666,0.711237917),
                        float3(-0.704418524,-0.042911743,0.708486503),
                        float3(0.550549162,-0.445924596,0.705724362),
                        float3(-0.105146840,0.703422716,0.702951367),
                        float3(-0.399155482,-0.591980174,0.700167391),
                        float3(0.696856392,0.167520277,0.697372300),
                        float3(-0.629378047,0.348513125,0.694565962),
                        float3(0.229527822,-0.684690700,0.691748238),
                        float3(0.294351535,0.662380403,0.688918990),
                        float3(-0.666942796,-0.290661628,0.686078075),
                        float3(0.690656498,-0.237058489,0.683225347),
                        float3(-0.350414458,0.643676225,0.680360658),
                        float3(-0.177052664,-0.713910344,0.677483856),
                        float3(0.615000901,0.408283929,0.674594786),
                        float3(-0.731883575,0.114780478,0.671693289),
                        float3(0.463776764,-0.581072705,0.668779205),
                        float3(0.050712673,0.744358012,0.665852367),
                        float3(-0.542092686,-0.516413008,0.662912607),
                        float3(0.751157925,0.014659345,0.659959753),
                        float3(-0.565730164,0.498305887,0.656993626),
                        float3(0.080827360,-0.752151955,0.654014048),
                        float3(0.449999783,0.611287224,0.651020833),
                        float3(-0.747254681,-0.147270386,0.648013792),
                        float3(0.652668563,-0.397502355,0.644992733),
                        float3(-0.213458851,0.736427827,0.641957456),
                        float3(-0.341179806,-0.689487647,0.638907759),
                        float3(0.719681075,0.278858880,0.635843436),
                        float3(-0.721390540,0.281433943,0.632764273),
                        float3(0.342936665,-0.697072499,0.629670052),
                        float3(0.218699231,0.748059170,0.626560552),
                        float3(-0.668708588,-0.405162868,0.623435542),
                        float3(0.769214325,-0.153439557,0.620294789),
                        float3(-0.465017024,0.634743879,0.617138052),
                        float3(-0.086144719,-0.784618355,0.613965085),
                        float3(0.595380183,0.521991918,0.610775634),
                        float3(-0.794077554,0.017326667,0.607569440),
                        float3(0.575597883,-0.550865412,0.604346238),
                        float3(-0.052484476,0.797444202,0.601105752),
                        float3(-0.501492015,-0.625366999,0.597847702),
                        float3(0.794618240,0.122744565,0.594571800),
                        float3(-0.670857142,0.447595040,0.591277748),
                        float3(0.192899756,-0.785548572,0.587965241),
                        float3(0.389549814,0.711655863,0.584633967),
                        float3(-0.770233975,-0.262390926,0.581283601),
                        float3(0.747384052,-0.327769286,0.577913813),
                        float3(-0.330658196,0.748723602,0.574524260),
                        float3(-0.262701022,-0.777699362,0.571114590),
                        float3(0.721117079,0.397145481,0.567684441),
                        float3(-0.802299364,0.194823908,0.564233440),
                        float3(0.461305060,-0.687564191,0.560761201),
                        float3(0.124644545,0.820924395,0.557267328),
                        float3(-0.648264145,-0.522602118,0.553751411),
                        float3(0.833360084,-0.052693408,0.550213027),
                        float3(-0.580519208,0.603464435,0.546651740),
                        float3(0.020479236,-0.839439531,0.543067100),
                        float3(0.553459291,0.634560626,0.539458641),
                        float3(-0.839045112,-0.094307609,0.535825881),
                        float3(0.684256634,-0.498587739,0.532168324),
                        float3(-0.168214854,0.832109901,0.528485454),
                        float3(-0.439231276,-0.729167513,0.524776738),
                        float3(0.818618689,0.241617606,0.521041625),
                        float3(-0.768887399,0.375811179,0.517279542),
                        float3(0.313930650,-0.798608585,0.513489898),
                        float3(0.308785472,0.803047886,0.509672076),
                        float3(-0.772169207,-0.384571632,0.505825439),
                        float3(0.831321340,-0.238645563,0.501949325),
                        float3(-0.452965788,0.739442438,0.498043045),
                        float3(-0.165912585,-0.853423921,0.494105884),
                        float3(0.700621758,0.518550651,0.490137098),
                        float3(-0.869118270,0.091133462,0.486135912),
                        float3(0.580780693,-0.655951150,0.482101519),
                        float3(0.014876738,0.878215838,0.478033079),
                        float3(-0.605723597,-0.639131871,0.473929715),
                        float3(0.880578842,0.062271806,0.469790512),
                        float3(-0.693106038,0.550279152,0.465614513),
                        float3(0.139713711,-0.876121826,0.461400721),
                        float3(0.490002628,0.742235171,0.457148089),
                        float3(-0.864812806,-0.216842535,0.452855523),
                        float3(0.786085401,-0.425320900,0.448521878),
                        float3(-0.293048654,0.846674000,0.444145950),
                        float3(-0.356699840,-0.824260789,0.439726477),
                        float3(0.821782114,0.367724126,0.435262134),
                        float3(-0.856406835,0.284640928,0.430751524),
                        float3(0.440267578,-0.790268205,0.426193178),
                        float3(0.209677532,0.882213669,0.421585549),
                        float3(-0.752317092,-0.510089079,0.416927002),
                        float3(0.901418919,-0.132370910,0.412215811),
                        float3(-0.576614963,0.708166336,0.407450150),
                        float3(-0.053305960,-0.913810210,0.402628085),
                        float3(0.658104784,0.639292553,0.397747564),
                        float3(-0.919227285,-0.026913266,0.392806409),
                        float3(0.697594755,-0.602470690,0.387802301),
                        float3(-0.107668221,0.917563719,0.382732772),
                        float3(-0.541649426,-0.751024483,0.377595187),
                        float3(0.908768219,0.188330690,0.372386728),
                        float3(-0.799118876,0.476070790,0.367104379),
                        float3(0.268267719,-0.892845483,0.361744903),
                        float3(0.406205948,0.841453268,0.356304820),
                        float3(-0.869856622,-0.346846626,0.350780380),
                        float3(0.877644891,-0.332564010,0.345167532),
                        float3(-0.423440048,0.839919133,0.339461890),
                        float3(-0.255688281,-0.907356258,0.333658695),
                        float3(0.803206416,0.497430978,0.327752765),
                        float3(-0.930298218,0.176152210,0.321738442),
                        float3(0.568217762,-0.759946841,0.315609529),
                        float3(0.094555065,0.946232643,0.309359217),
                        float3(-0.710422365,-0.635219008,0.302979991),
                        float3(0.954974725,-0.011517374,0.296463531),
                        float3(-0.697878370,0.654966721,0.289800578),
                        float3(0.072323845,-0.956394864,0.282980786),
                        float3(0.593963162,0.755669165,0.275992527),
                        float3(-0.950420132,-0.156320015,0.268822665),
                        float3(0.808098787,-0.527841809,0.261456258),
                        float3(-0.239816060,0.937035289,0.253876200),
                        float3(-0.457076597,-0.854712881,0.246062746),
                        float3(0.916283348,0.322155554,0.237992910),
                        float3(-0.895099246,0.382181847,0.229639663),
                        float3(0.402685920,-0.888265684,0.220970869),
                        float3(0.303708500,0.928891421,0.211947812),
                        float3(-0.853141668,-0.480763632,0.202523147),
                        float3(0.955771937,-0.222240025,0.192637938),
                        float3(-0.555759384,0.811127846,0.182217247),
                        float3(-0.138388042,-0.975475205,0.171163299),
                        float3(0.762496652,0.627063180,0.159344360),
                        float3(-0.987790001,0.052787684,0.146575492),
                        float3(0.694089310,-0.707574664,0.132582521),
                        float3(-0.033907247,0.992561546,0.116926793),
                        float3(-0.646740425,-0.756281163,0.098821177),
                        float3(0.989693148,0.121029326,0.076546554),
                        float3(-0.813115846,0.580421826,0.044194174)};
                        float blocked = 0.0;
                        for (int i = 0; i < 256; ++i) {
                            float3 ray = tangent*samples[i].x + bitangent*samples[i].y + n*samples[i].z;
                            float b = dot(delta,ray);
                            blocked += (b > 0.0 && b*b > c) ? 1.0 : 0.0;
                        }
                        _surface.ambientOcclusion = 1.0 - blocked / 256.0;
                        """
                        func apply(_ node: SCNNode) {
                            for m in node.geometry?.materials ?? [] {
                                var modifiers = m.shaderModifiers ?? [:]
                                modifiers[.surface] = shader
                                m.shaderModifiers = modifiers
                            }
                        }
                        apply(receiver)
                        receiver.enumerateChildNodes { node, _ in apply(node) }
                    }
                }
                for view in ["entry", "detail", "orbit"] {
                    if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                    if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                    for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                    try capture(s, name: "compare/gap\(gap)-\(enabled ? "on" : "off")-\(view)")
                }
            }
        }
    }

    /// Diagnostic only: shared packed positions, no production integration.
    /// Dense, static layouts; union rays are a visual oracle only.
    func testDenseBallOcclusionReference() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let r = AngleSceneCalculator.ballRadius
        let spacing = 2*r+0.002
        for layout in ["chain", "hex"] {
            for mode in ["off", "product", "union"] {
                let s = try scene(mobile:true)
                s.hideAllBalls()
                let y = s.surfaceY+r
                let keys = layout == "chain" ? ["cueBall","_3","_1"] : ["cueBall","_3","_1","_2","_6","_7","_8"]
                var centers:[SCNVector3]=[SCNVector3(-0.45,y,0)]
                for index in 1..<keys.count {
                    if layout == "chain" { centers.append(SCNVector3(-0.45,y,Float(index)*spacing)) }
                    else {
                        let angle=Float(index-1)*Float.pi/3
                        centers.append(SCNVector3(-0.45+spacing*cos(angle),y,spacing*sin(angle)))
                    }
                }
                for i in centers.indices {
                    XCTAssertLessThan(abs(centers[i].x)+r,AngleSceneCalculator.innerLength/2)
                    XCTAssertLessThan(abs(centers[i].z)+r,AngleSceneCalculator.innerWidth/2)
                    for j in centers.indices where j<i {
                        XCTAssertGreaterThanOrEqual(simd_distance(SIMD3(centers[i].x,centers[i].y,centers[i].z),SIMD3(centers[j].x,centers[j].y,centers[j].z)),2*r)
                    }
                    s.showBall(key:keys[i],scenePosition:centers[i])
                }
                s.setCueBallHomeOrientation(simd_quatf(angle:0,axis:SIMD3<Float>(0,1,0)))
                if mode == "product" { _ = try installBallOcclusionPrototype(s)(false) }
                if mode == "union" {
                    for (receiverIndex,key) in keys.enumerated() {
                        let receiver=try XCTUnwrap(s.allBallNodes[key])
                        var shader="""
                        #pragma body
                        float3 p=(scn_frame.inverseViewTransform*float4(_surface.position,1.0)).xyz;
                        float3 n=normalize((scn_frame.inverseViewTransform*float4(_surface.normal,0.0)).xyz);
                        float3 axis=abs(n.y)<0.99 ? float3(0,1,0) : float3(1,0,0);
                        float3 tangent=normalize(cross(axis,n));
                        float3 bitangent=cross(n,tangent);
                        float3 samples[256] = {float3(0.044194174,0.000000000,0.999022960),
                        float3(-0.056443047,0.051706455,0.997066008),
                        float3(0.008639513,-0.098442795,0.995105208),
                        float3(0.071142805,0.092793191,0.993140536),
                        float3(-0.130555797,-0.023093482,0.991171970),
                        float3(0.123673848,-0.078671179,0.989199487),
                        float3(-0.041366482,0.153881250,0.987223062),
                        float3(-0.078890367,-0.151898601,0.985242673),
                        float3(0.171160540,0.062507555,0.983258295),
                        float3(-0.178064022,0.073502240,0.981269904),
                        float3(0.085838625,-0.183432155,0.979277476),
                        float3(0.063432560,0.202232998,0.977280986),
                        float3(-0.191186473,-0.110796469,0.975280408),
                        float3(0.224283496,-0.049308097,0.973275719),
                        float3(-0.136876726,0.194693058,0.971266892),
                        float3(-0.031621693,-0.244022424,0.969253901),
                        float3(0.194126181,0.163609751,0.967236721),
                        float3(-0.261232989,0.010802804,0.965215326),
                        float3(0.190549412,-0.189622115,0.963189688),
                        float3(-0.012748494,0.275697934,0.961159781),
                        float3(-0.181308377,-0.217268031,0.959125578),
                        float3(0.287212489,0.038644034,0.957087052),
                        float3(-0.243354561,0.169319765,0.955044174),
                        float3(0.066498463,-0.295592336,0.952996918),
                        float3(0.153807486,0.268414572,0.950945253),
                        float3(-0.300678919,-0.095924776,0.948889153),
                        float3(0.292071305,-0.134944351,0.946828588),
                        float3(-0.126532587,0.302343148,0.944763529),
                        float3(-0.112927546,-0.313967346,0.942693946),
                        float3(0.300488080,0.157928113,0.940619809),
                        float3(-0.333766650,0.087979818,0.938541089),
                        float3(0.189715267,-0.295050830,0.936457754),
                        float3(0.060349547,0.351156742,0.934369774),
                        float3(-0.286003904,-0.221497499,0.932277118),
                        float3(0.365850965,-0.030310005,0.930179754),
                        float3(-0.252880136,0.273356017,0.928077650),
                        float3(0.001842014,-0.377590694,0.925970774),
                        float3(0.257152473,0.283473069,0.923859094),
                        float3(-0.386147433,-0.035788057,0.921742575),
                        float3(0.312893654,-0.237475128,0.919621186),
                        float3(-0.071190284,0.391324761,0.917494891),
                        float3(-0.214441970,-0.340769741,0.915363657),
                        float3(0.392960067,0.107694063,0.913227450),
                        float3(-0.366742761,0.188206330,0.911086234),
                        float3(0.144930838,-0.390926051,0.908939973),
                        float3(0.158955734,0.390470805,0.906788633),
                        float3(-0.385131962,-0.182521224,0.904632177),
                        float3(0.411631651,-0.126910437,0.902470567),
                        float3(-0.220078265,0.375524543,0.900303768),
                        float3(-0.092321620,-0.429925684,0.898131741),
                        float3(0.362088678,0.257210836,0.895954449),
                        float3(-0.445078681,0.055469299,0.893771853),
                        float3(0.293527131,-0.344847718,0.891583914),
                        float3(0.016659950,0.456844417,0.889390592),
                        float3(-0.323863479,-0.328638209,0.887191848),
                        float3(0.465007065,0.023776124,0.884987641),
                        float3(-0.362161557,0.299235913,0.882777931),
                        float3(0.065487661,-0.469383363,0.880562675),
                        float3(0.271102445,0.393724636,0.878341833),
                        float3(-0.469824511,-0.108105522,0.876115361),
                        float3(0.422968375,-0.239636973,0.873883216),
                        float3(-0.151245949,0.466217801,0.871645355),
                        float3(-0.205048547,-0.449550574,0.869401734),
                        float3(0.458487934,0.194513983,0.867152308),
                        float3(-0.473149192,0.167579734,0.864897031),
                        float3(0.237507008,-0.446598025,0.862635859),
                        float3(0.127504668,0.493465485,0.860368744),
                        float3(-0.430550281,-0.279818388,0.858095639),
                        float3(0.510226960,-0.085126813,0.855816496),
                        float3(-0.321041162,0.410386339,0.853531268),
                        float3(-0.040776455,-0.523190124,0.851239904),
                        float3(0.386187259,0.360771778,0.848942357),
                        float3(-0.532142995,-0.005192067,0.846638574),
                        float3(0.398613820,-0.358073174,0.844328505),
                        float3(-0.052403360,0.536907360,0.842012099),
                        float3(-0.326202586,-0.434181699,0.839689303),
                        float3(0.537340743,0.100464180,0.837360063),
                        float3(-0.467104279,0.290771332,0.835024326),
                        float3(0.148966820,-0.533338084,0.832682037),
                        float3(0.252011194,0.497028403,0.830333141),
                        float3(-0.524833093,-0.197492656,0.827977581),
                        float3(0.523622283,-0.210188200,0.825615301),
                        float3(-0.245615805,0.511799278,0.823246242),
                        float3(-0.165600602,-0.546578737,0.820870346),
                        float3(0.494250626,0.292906886,0.818487553),
                        float3(-0.565618226,0.118576548,0.816097804),
                        float3(0.338936837,-0.472241936,0.813701035),
                        float3(0.069471490,0.580491677,0.811297187),
                        float3(-0.445868797,-0.383280760,0.808886194),
                        float3(0.590983063,-0.018665310,0.806467994),
                        float3(-0.425521762,0.415267209,0.804042521),
                        float3(0.033440774,-0.596911710,0.801609709),
                        float3(0.380612838,0.465254761,0.799169491),
                        float3(-0.598134314,-0.086427524,0.796721799),
                        float3(0.502090210,-0.342119930,0.794266564),
                        float3(-0.139861187,0.594546654,0.791803716),
                        float3(-0.300039867,-0.535657730,0.789333184),
                        float3(0.586084968,0.193297143,0.786854895),
                        float3(-0.565609598,0.254659394,0.784368775),
                        float3(0.246283698,-0.572726999,0.781874750),
                        float3(0.206298522,0.591624074,0.779372745),
                        float3(-0.554492682,-0.298365951,0.776862681),
                        float3(0.613408522,-0.155308115,0.774344481),
                        float3(-0.349089746,0.531444470,0.771818065),
                        float3(-0.102067201,-0.630702316,0.769283352),
                        float3(0.503687298,0.398005630,0.766740259),
                        float3(-0.643279492,0.046980000,0.764188704),
                        float3(0.444672821,-0.471368176,0.761628600),
                        float3(-0.009527278,0.650951116,0.759059863),
                        float3(-0.434675415,-0.488663134,0.756482402),
                        float3(0.653567367,0.067009865,0.753896130),
                        float3(-0.529564828,0.393837489,0.751300955),
                        float3(0.125008053,-0.651019287,0.748696784),
                        float3(0.349121545,0.566986351,0.746083524),
                        float3(-0.643240208,-0.183050977,0.743461078),
                        float3(0.600559947,-0.300831556,0.740829349),
                        float3(-0.240660522,0.630206822,0.738188238),
                        float3(-0.249306157,-0.629945089,0.735537643),
                        float3(0.611939890,0.297355336,0.732877462),
                        float3(-0.654831711,0.194916148,0.730207590),
                        float3(0.352654905,-0.588504582,0.727527920),
                        float3(0.138061710,0.674943212,0.724838344),
                        float3(-0.560010438,-0.406083654,0.722138751),
                        float3(0.690039195,-0.079169342,0.719429027),
                        float3(-0.457175051,0.526610955,0.716709059),
                        float3(-0.018688540,-0.699917933,0.713978729),
                        float3(0.488502791,0.505475666,0.711237917),
                        float3(-0.704418524,-0.042911743,0.708486503),
                        float3(0.550549162,-0.445924596,0.705724362),
                        float3(-0.105146840,0.703422716,0.702951367),
                        float3(-0.399155482,-0.591980174,0.700167391),
                        float3(0.696856392,0.167520277,0.697372300),
                        float3(-0.629378047,0.348513125,0.694565962),
                        float3(0.229527822,-0.684690700,0.691748238),
                        float3(0.294351535,0.662380403,0.688918990),
                        float3(-0.666942796,-0.290661628,0.686078075),
                        float3(0.690656498,-0.237058489,0.683225347),
                        float3(-0.350414458,0.643676225,0.680360658),
                        float3(-0.177052664,-0.713910344,0.677483856),
                        float3(0.615000901,0.408283929,0.674594786),
                        float3(-0.731883575,0.114780478,0.671693289),
                        float3(0.463776764,-0.581072705,0.668779205),
                        float3(0.050712673,0.744358012,0.665852367),
                        float3(-0.542092686,-0.516413008,0.662912607),
                        float3(0.751157925,0.014659345,0.659959753),
                        float3(-0.565730164,0.498305887,0.656993626),
                        float3(0.080827360,-0.752151955,0.654014048),
                        float3(0.449999783,0.611287224,0.651020833),
                        float3(-0.747254681,-0.147270386,0.648013792),
                        float3(0.652668563,-0.397502355,0.644992733),
                        float3(-0.213458851,0.736427827,0.641957456),
                        float3(-0.341179806,-0.689487647,0.638907759),
                        float3(0.719681075,0.278858880,0.635843436),
                        float3(-0.721390540,0.281433943,0.632764273),
                        float3(0.342936665,-0.697072499,0.629670052),
                        float3(0.218699231,0.748059170,0.626560552),
                        float3(-0.668708588,-0.405162868,0.623435542),
                        float3(0.769214325,-0.153439557,0.620294789),
                        float3(-0.465017024,0.634743879,0.617138052),
                        float3(-0.086144719,-0.784618355,0.613965085),
                        float3(0.595380183,0.521991918,0.610775634),
                        float3(-0.794077554,0.017326667,0.607569440),
                        float3(0.575597883,-0.550865412,0.604346238),
                        float3(-0.052484476,0.797444202,0.601105752),
                        float3(-0.501492015,-0.625366999,0.597847702),
                        float3(0.794618240,0.122744565,0.594571800),
                        float3(-0.670857142,0.447595040,0.591277748),
                        float3(0.192899756,-0.785548572,0.587965241),
                        float3(0.389549814,0.711655863,0.584633967),
                        float3(-0.770233975,-0.262390926,0.581283601),
                        float3(0.747384052,-0.327769286,0.577913813),
                        float3(-0.330658196,0.748723602,0.574524260),
                        float3(-0.262701022,-0.777699362,0.571114590),
                        float3(0.721117079,0.397145481,0.567684441),
                        float3(-0.802299364,0.194823908,0.564233440),
                        float3(0.461305060,-0.687564191,0.560761201),
                        float3(0.124644545,0.820924395,0.557267328),
                        float3(-0.648264145,-0.522602118,0.553751411),
                        float3(0.833360084,-0.052693408,0.550213027),
                        float3(-0.580519208,0.603464435,0.546651740),
                        float3(0.020479236,-0.839439531,0.543067100),
                        float3(0.553459291,0.634560626,0.539458641),
                        float3(-0.839045112,-0.094307609,0.535825881),
                        float3(0.684256634,-0.498587739,0.532168324),
                        float3(-0.168214854,0.832109901,0.528485454),
                        float3(-0.439231276,-0.729167513,0.524776738),
                        float3(0.818618689,0.241617606,0.521041625),
                        float3(-0.768887399,0.375811179,0.517279542),
                        float3(0.313930650,-0.798608585,0.513489898),
                        float3(0.308785472,0.803047886,0.509672076),
                        float3(-0.772169207,-0.384571632,0.505825439),
                        float3(0.831321340,-0.238645563,0.501949325),
                        float3(-0.452965788,0.739442438,0.498043045),
                        float3(-0.165912585,-0.853423921,0.494105884),
                        float3(0.700621758,0.518550651,0.490137098),
                        float3(-0.869118270,0.091133462,0.486135912),
                        float3(0.580780693,-0.655951150,0.482101519),
                        float3(0.014876738,0.878215838,0.478033079),
                        float3(-0.605723597,-0.639131871,0.473929715),
                        float3(0.880578842,0.062271806,0.469790512),
                        float3(-0.693106038,0.550279152,0.465614513),
                        float3(0.139713711,-0.876121826,0.461400721),
                        float3(0.490002628,0.742235171,0.457148089),
                        float3(-0.864812806,-0.216842535,0.452855523),
                        float3(0.786085401,-0.425320900,0.448521878),
                        float3(-0.293048654,0.846674000,0.444145950),
                        float3(-0.356699840,-0.824260789,0.439726477),
                        float3(0.821782114,0.367724126,0.435262134),
                        float3(-0.856406835,0.284640928,0.430751524),
                        float3(0.440267578,-0.790268205,0.426193178),
                        float3(0.209677532,0.882213669,0.421585549),
                        float3(-0.752317092,-0.510089079,0.416927002),
                        float3(0.901418919,-0.132370910,0.412215811),
                        float3(-0.576614963,0.708166336,0.407450150),
                        float3(-0.053305960,-0.913810210,0.402628085),
                        float3(0.658104784,0.639292553,0.397747564),
                        float3(-0.919227285,-0.026913266,0.392806409),
                        float3(0.697594755,-0.602470690,0.387802301),
                        float3(-0.107668221,0.917563719,0.382732772),
                        float3(-0.541649426,-0.751024483,0.377595187),
                        float3(0.908768219,0.188330690,0.372386728),
                        float3(-0.799118876,0.476070790,0.367104379),
                        float3(0.268267719,-0.892845483,0.361744903),
                        float3(0.406205948,0.841453268,0.356304820),
                        float3(-0.869856622,-0.346846626,0.350780380),
                        float3(0.877644891,-0.332564010,0.345167532),
                        float3(-0.423440048,0.839919133,0.339461890),
                        float3(-0.255688281,-0.907356258,0.333658695),
                        float3(0.803206416,0.497430978,0.327752765),
                        float3(-0.930298218,0.176152210,0.321738442),
                        float3(0.568217762,-0.759946841,0.315609529),
                        float3(0.094555065,0.946232643,0.309359217),
                        float3(-0.710422365,-0.635219008,0.302979991),
                        float3(0.954974725,-0.011517374,0.296463531),
                        float3(-0.697878370,0.654966721,0.289800578),
                        float3(0.072323845,-0.956394864,0.282980786),
                        float3(0.593963162,0.755669165,0.275992527),
                        float3(-0.950420132,-0.156320015,0.268822665),
                        float3(0.808098787,-0.527841809,0.261456258),
                        float3(-0.239816060,0.937035289,0.253876200),
                        float3(-0.457076597,-0.854712881,0.246062746),
                        float3(0.916283348,0.322155554,0.237992910),
                        float3(-0.895099246,0.382181847,0.229639663),
                        float3(0.402685920,-0.888265684,0.220970869),
                        float3(0.303708500,0.928891421,0.211947812),
                        float3(-0.853141668,-0.480763632,0.202523147),
                        float3(0.955771937,-0.222240025,0.192637938),
                        float3(-0.555759384,0.811127846,0.182217247),
                        float3(-0.138388042,-0.975475205,0.171163299),
                        float3(0.762496652,0.627063180,0.159344360),
                        float3(-0.987790001,0.052787684,0.146575492),
                        float3(0.694089310,-0.707574664,0.132582521),
                        float3(-0.033907247,0.992561546,0.116926793),
                        float3(-0.646740425,-0.756281163,0.098821177),
                        float3(0.989693148,0.121029326,0.076546554),
                        float3(-0.813115846,0.580421826,0.044194174)};
                        float blocked=0.0;
                        for (int i=0;i<256;++i) {
                            float3 ray=tangent*samples[i].x+bitangent*samples[i].y+n*samples[i].z;
                            float hit=0.0;

                        """
                        for other in centers.indices where other != receiverIndex {
                            let c=centers[other]
                            shader += """
                            {
                                float3 delta=float3(\(c.x),\(c.y),\(c.z))-p;
                                float b=dot(delta,ray);
                                hit=max(hit,(b>0.0 && b*b>dot(delta,delta)-\(r*r)) ? 1.0 : 0.0);
                            }

                            """
                        }
                        shader += "blocked+=hit; }\n_surface.ambientOcclusion=1.0-blocked/256.0;"
                        func apply(_ node:SCNNode) {
                            for m in node.geometry?.materials ?? [] {
                                var modifiers=m.shaderModifiers ?? [:];modifiers[.surface]=shader;m.shaderModifiers=modifiers
                            }
                        }
                        apply(receiver);receiver.enumerateChildNodes { node,_ in apply(node) }
                    }
                }
                for view in ["entry","detail","orbit"] {
                    if view == "detail" { s.cameraRig?.handleObservationPinch(scale:2) }
                    if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX:180) }
                    for _ in 0..<120 { s.cameraRig?.update(deltaTime:1/60) }
                    try capture(s,name:"compare/\(layout)-\(mode)-\(view)")
                }
            }
        }
    }

    private func installBallOcclusionPrototype(_ scene: AngleTrainingScene) throws -> (Bool) -> [SIMD4<Float>] {
        let balls = scene.allBallNodes.sorted { $0.key < $1.key }.map(\.value)
        let radius = AngleSceneCalculator.ballRadius
        let groups = (balls.count + 3) / 4
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r16Float, width: 64, height: 64, mipmapped: false)
        descriptor.storageMode = .shared; descriptor.usage = .shaderRead
        let texture = try XCTUnwrap(device.makeTexture(descriptor: descriptor))
        let data = try Data(contentsOf: directory.appendingPathComponent("sphere-ao-64.r16f"))
        XCTAssertEqual(data.count, 8192)
        data.withUnsafeBytes { texture.replace(region: MTLRegionMake2D(0,0,64,64), mipmapLevel: 0, withBytes: $0.baseAddress!, bytesPerRow: 128) }
        var targets: [SCNMaterial] = []
        for (receiverIndex, receiver) in balls.enumerated() {
            var shader = "#pragma arguments\ntexture2d<float> sphereVisibility;\n"
            for group in 0..<groups { shader += "float4x4 sphereGroup\(group);\n" }
            shader += """
            #pragma body
            float3 p = (scn_frame.inverseViewTransform * float4(_surface.position,1.0)).xyz;
            float3 n = normalize((scn_frame.inverseViewTransform * float4(_surface.normal,0.0)).xyz);
            constexpr sampler sphereSampler(coord::normalized,address::clamp_to_edge,filter::linear);
            float visibility = 1.0;

            """
            for index in balls.indices where index != receiverIndex {
                shader += """
                {
                    float4 other = sphereGroup\(index / 4)[\(index % 4)];
                    if (other.w > 0.0) {
                        float3 delta = other.xyz-p;
                        float inverseDistance = rsqrt(max(dot(delta,delta),1e-10));
                        float normalDot = clamp(dot(n,delta)*inverseDistance,-1.0,1.0);
                        float alpha = asin(clamp(\(radius)*inverseDistance,0.0,1.0));
                        float2 uv = float2((normalDot+1.0)*0.5,alpha/1.5707963267948966);
                        float blocked = sphereVisibility.sample(sphereSampler,(uv*63.0+0.5)/64.0).r;
                        visibility *= 1.0-other.w*blocked;
                    }
                }

                """
            }
            shader += "_surface.ambientOcclusion = visibility;"
            func apply(_ node: SCNNode) {
                for m in node.geometry?.materials ?? [] {
                    var modifiers = m.shaderModifiers ?? [:]; modifiers[.surface] = shader
                    m.shaderModifiers = modifiers
                    m.setValue(SCNMaterialProperty(contents: texture), forKey: "sphereVisibility")
                    targets.append(m)
                }
            }
            apply(receiver); receiver.enumerateChildNodes { node, _ in apply(node) }
        }
        var previous = Array(repeating: SIMD4<Float>(repeating: .nan), count: balls.count)
        return { presentation in
            var dirty: UInt = 0
            for (index,node) in balls.enumerated() {
                let shown = presentation ? node.presentation : node
                let p = shown.worldPosition
                let weight: Float = node.isHidden || node.parent == nil ? 0 : Float(shown.opacity)
                let value = SIMD4(p.x,p.y,p.z,weight)
                if value != previous[index] { previous[index] = value; dirty |= 1 << (index / 4) }
            }
            SCNTransaction.begin(); SCNTransaction.disableActions = true
            for group in 0..<groups where dirty & (1 << group) != 0 {
                func column(_ offset: Int) -> SIMD4<Float> { group*4+offset < previous.count ? previous[group*4+offset] : .zero }
                let matrix = simd_float4x4(columns:(column(0),column(1),column(2),column(3)))
                let value = NSValue(scnMatrix4: SCNMatrix4(matrix))
                for m in targets { m.setValue(value,forKey:"sphereGroup\(group)") }
            }
            SCNTransaction.commit()
            return previous
        }
    }

    func testDynamicBallOcclusionPrototype() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for enabled in [false,true] {
            let s = try scene(mobile:true)
            let r = AngleSceneCalculator.ballRadius; let y = s.surfaceY+r
            s.applyBallLayout(cueBallPosition: SCNVector3(-0.45,y,0), targetBallNumber:3, targetPosition:SCNVector3(-0.45,y,2*r+0.002))
            s.setCueBallHomeOrientation(simd_quatf(angle:0,axis:SIMD3<Float>(0,1,0)))
            s.cameraRig?.handleObservationPinch(scale:2)
            for _ in 0..<120 { s.cameraRig?.update(deltaTime:1/60) }
            let target = try XCTUnwrap(s.allBallNodes["_3"])
            let targetIndex = try XCTUnwrap(s.allBallNodes.keys.sorted().firstIndex(of:"_3"))
            let update = enabled ? try installBallOcclusionPrototype(s) : nil
            var values = update?(false) ?? []
            let renderer = SCNRenderer(device:try XCTUnwrap(MTLCreateSystemDefaultDevice()),options:nil)
            renderer.scene=s; renderer.pointOfView=s.cameraNode; renderer.autoenablesDefaultLighting=false
            let delegate = RenderContactFrameUpdater {
                s.contactOcclusion?.renderer(renderer,didApplyAnimationsAtTime:0)
                values = update?(true) ?? []
            }
            renderer.delegate=delegate
            let size=CGSize(width:1176,height:2000)
            _=renderer.snapshot(atTime:0,with:size,antialiasingMode:.multisampling4X)
            target.runAction(.sequence([.move(by:SCNVector3(0,0,0.15),duration:1),.fadeOut(duration:0.5),.removeFromParentNode()]))
            let dir=directory.appendingPathComponent(enabled ? "dynamic/on" : "dynamic/off")
            try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
            var rows:[[String:Any]]=[]
            for frame in 0...120 {
                let shot=renderer.snapshot(atTime:Double(frame)/60,with:size,antialiasingMode:.multisampling4X)
                if enabled && frame < 80 {
                    let p=target.presentation.worldPosition
                    XCTAssertEqual(values[targetIndex].x,p.x,accuracy:0.00001)
                    XCTAssertEqual(values[targetIndex].z,p.z,accuracy:0.00001)
                    XCTAssertEqual(values[targetIndex].w,Float(target.presentation.opacity),accuracy:0.00001)
                }
                if enabled && frame==120 { XCTAssertEqual(values[targetIndex].w,0); XCTAssertNil(target.parent) }
                if frame % 10 == 0 {
                    try XCTUnwrap(shot.pngData()).write(to:dir.appendingPathComponent(String(format:"%03d.png",frame)))
                    rows.append(["frame":frame,"targetOpacity":target.presentation.opacity,"attached":target.parent != nil,"uniforms":values.map { [$0.x,$0.y,$0.z,$0.w] }])
                }
            }
            try JSONSerialization.data(withJSONObject:rows,options:[.prettyPrinted,.sortedKeys]).write(to:dir.appendingPathComponent("samples.json"))
            withExtendedLifetime(delegate) {}
        }
    }

    func testStaticBallMutualOcclusionLUT() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r16Float, width: 64, height: 64, mipmapped: false)
        descriptor.storageMode = .shared
        descriptor.usage = .shaderRead
        let lookup = try XCTUnwrap(device.makeTexture(descriptor: descriptor))
        let data = try Data(contentsOf: directory.appendingPathComponent("sphere-ao-64.r16f"))
        XCTAssertEqual(data.count, 64 * 64 * 2)
        data.withUnsafeBytes { bytes in
            lookup.replace(region: MTLRegionMake2D(0, 0, 64, 64), mipmapLevel: 0, withBytes: bytes.baseAddress!, bytesPerRow: 64 * 2)
        }
        let radius = AngleSceneCalculator.ballRadius
        for gap: Float in [0.002, 0.15] {
            for enabled in [false, true] {
                let s = try scene(mobile: true)
                let y = s.surfaceY + radius
                s.applyBallLayout(cueBallPosition: SCNVector3(-0.45, y, 0), targetBallNumber: 3,
                                  targetPosition: SCNVector3(-0.45, y, 2 * radius + gap))
                s.setCueBallHomeOrientation(simd_quatf(angle: 0, axis: SIMD3<Float>(0, 1, 0)))
                let cue = try XCTUnwrap(s.cueBallNode)
                let target = try XCTUnwrap(s.allBallNodes["_3"])
                XCTAssertGreaterThanOrEqual(simd_distance(cue.simdWorldPosition, target.simdWorldPosition), 2 * radius)
                if enabled {
                    for (receiver, occluder) in [(cue, target), (target, cue)] {
                        let center = occluder.worldPosition
                        let shader = """
                        #pragma arguments
                        texture2d<float> sphereVisibility;
                        #pragma body
                        float3 p = (scn_frame.inverseViewTransform * float4(_surface.position, 1.0)).xyz;
                        float3 n = normalize((scn_frame.inverseViewTransform * float4(_surface.normal, 0.0)).xyz);
                        float3 delta = float3(\(center.x),\(center.y),\(center.z)) - p;
                        float inverseDistance = rsqrt(dot(delta,delta));
                        float normalDot = clamp(dot(n,delta)*inverseDistance,-1.0,1.0);
                        float alpha = asin(clamp(\(radius)*inverseDistance,0.0,1.0));
                        float2 coordinate = float2((normalDot+1.0)*0.5,alpha/1.5707963267948966);
                        constexpr sampler lookupSampler(coord::normalized,address::clamp_to_edge,filter::linear);
                        float occluded = sphereVisibility.sample(lookupSampler,(coordinate*63.0+0.5)/64.0).r;
                        _surface.ambientOcclusion = 1.0-occluded;
                        """
                        func apply(_ node: SCNNode) {
                            for m in node.geometry?.materials ?? [] {
                                var modifiers = m.shaderModifiers ?? [:]
                                modifiers[.surface] = shader
                                m.shaderModifiers = modifiers
                                m.setValue(SCNMaterialProperty(contents: lookup), forKey: "sphereVisibility")
                            }
                        }
                        apply(receiver)
                        receiver.enumerateChildNodes { node, _ in apply(node) }
                    }
                }
                for view in ["entry", "detail", "orbit"] {
                    if view == "detail" { s.cameraRig?.handleObservationPinch(scale: 2) }
                    if view == "orbit" { s.cameraRig?.handleObservationPan(deltaX: 180) }
                    for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                    try capture(s, name: "compare/gap\(gap)-\(enabled ? "on" : "off")-\(view)")
                }
            }
        }
    }

    func testCandidateContactCases() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let radius = AngleSceneCalculator.ballRadius
        let halfLength = AngleSceneCalculator.innerLength / 2
        let halfWidth = AngleSceneCalculator.innerWidth / 2
        let layouts: [(String, SIMD2<Float>, SIMD2<Float>)] = [
            ("rail", SIMD2(0.35, halfWidth - radius - 0.002), SIMD2(-0.45, 0)),
            ("corner", SIMD2(halfLength - 0.12, halfWidth - 0.12), SIMD2(-0.45, 0)),
            ("middle", SIMD2(0.06, halfWidth - 0.10), SIMD2(-0.45, 0)),
            ("adjacent", SIMD2(0.35, 0.12), SIMD2(0.35 - 2 * radius - 0.002, 0.12))
        ]
        for mobile in [false, true] {
            for (name, target, cue) in layouts {
                for position in [target, cue] {
                    XCTAssertLessThanOrEqual(abs(position.x) + radius, halfLength)
                    XCTAssertLessThanOrEqual(abs(position.y) + radius, halfWidth)
                }
                XCTAssertGreaterThanOrEqual(simd_distance(target, cue), 2 * radius)
                let s = try scene(mobile: mobile)
                let y = s.surfaceY + radius
                s.applyBallLayout(cueBallPosition: SCNVector3(cue.x, y, cue.y), targetBallNumber: 3,
                                  targetPosition: SCNVector3(target.x, y, target.y))
                s.setCueBallHomeOrientation(simd_quatf(angle: 0, axis: SIMD3<Float>(0, 1, 0)))
                // Use the existing observation gesture to inspect the whole table.
                s.cameraRig?.handleObservationPinch(scale: 0.5)
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "contact/\(mobile ? "mobile" : "baseline")-\(name)")
            }
        }
    }

    func testOffsetKeyContactComparison() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let radius = AngleSceneCalculator.ballRadius
        let halfLength = AngleSceneCalculator.innerLength / 2
        let halfWidth = AngleSceneCalculator.innerWidth / 2
        let layouts: [(String, SIMD2<Float>, SIMD2<Float>)] = [
            ("rail", SIMD2(0.35, halfWidth - radius - 0.002), SIMD2(-0.45, 0)),
            ("corner", SIMD2(halfLength - 0.12, halfWidth - 0.12), SIMD2(-0.45, 0)),
            ("middle", SIMD2(0.06, halfWidth - 0.10), SIMD2(-0.45, 0)),
            ("adjacent", SIMD2(0.35, 0.12), SIMD2(0.35 - 2 * radius - 0.002, 0.12))
        ]
        for mobile in [false, true] {
            for (name, target, cue) in layouts {
                for position in [target, cue] {
                    XCTAssertLessThanOrEqual(abs(position.x) + radius, halfLength)
                    XCTAssertLessThanOrEqual(abs(position.y) + radius, halfWidth)
                }
                XCTAssertGreaterThanOrEqual(simd_distance(target, cue), 2 * radius)
                let s = try scene(mobile: true)
                if !mobile {
                    s.lightingEnvironment.intensity = 0.7
                    s.rootNode.enumerateChildNodes { node, _ in
                        if node.light?.castsShadow == true {
                            node.light?.intensity = 8
                            node.position = SCNVector3(0,s.surfaceY+2.2,0)
                            node.eulerAngles = SCNVector3(-Float.pi/2,0,0)
                        }
                    }
                }
                let y = s.surfaceY + radius
                s.applyBallLayout(cueBallPosition: SCNVector3(cue.x, y, cue.y), targetBallNumber: 3,
                                  targetPosition: SCNVector3(target.x, y, target.y))
                s.setCueBallHomeOrientation(simd_quatf(angle: 0, axis: SIMD3<Float>(0, 1, 0)))
                // Use the existing observation gesture to inspect the whole table.
                s.cameraRig?.handleObservationPinch(scale: 0.5)
                for _ in 0..<120 { s.cameraRig?.update(deltaTime: 1/60) }
                try capture(s, name: "contact/\(mobile ? "mobile" : "baseline")-\(name)")
            }
        }
    }

    private func lightCandidate(_ s: AngleTrainingScene) {
        materials(s) { $0.shaderModifiers = nil }
        s.lightingEnvironment.contents = MobileTableRendering.environmentURL
        s.lightingEnvironment.intensity = 0.35
        s.rootNode.enumerateChildNodes { n,_ in
            if n.light?.type == .ambient { n.light?.intensity = 120 }
        }
    }

    func testShadowAblation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for variant in 0..<3 {
            let s = try scene(); lightCandidate(s)
            if variant == 0 || variant == 2 { s.cameraNode.camera?.screenSpaceAmbientOcclusionIntensity = 0 }
            s.rootNode.enumerateChildNodes { n,_ in
                guard let light = n.light, light.castsShadow else { return }
                if variant == 1 { light.castsShadow = false }
                if variant == 2 {
                    light.shadowMapSize = CGSize(width: 1024,height: 1024)
                    light.shadowSampleCount = 8
                    light.shadowRadius = 3
                    light.shadowBias = 0.002
                    light.shadowColor = UIColor(white:0,alpha:0.55)
                }
            }
            try capture(s,name:"W2/S\(variant)")
        }
    }

    private func shadowCandidate(_ s: AngleTrainingScene, size: CGFloat = 1024) {
        s.cameraNode.camera?.screenSpaceAmbientOcclusionIntensity = 0
        s.rootNode.enumerateChildNodes { n,_ in
            guard let light = n.light, light.castsShadow else { return }
            light.shadowMapSize = CGSize(width:size,height:size)
            light.shadowSampleCount = 8
            light.shadowRadius = 3
            light.shadowBias = 0.002
            light.shadowColor = UIColor(white:0,alpha:0.85)
        }
    }

    func testShadowRefinement() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for variant in 3..<6 {
            let s = try scene();lightCandidate(s);shadowCandidate(s,size:variant >= 4 ? 2048 : 1024)
            if variant == 5 {
                s.cameraNode.camera?.screenSpaceAmbientOcclusionRadius = 0.04
                s.cameraNode.camera?.screenSpaceAmbientOcclusionIntensity = 0.25
            }
            try capture(s,name:"W2/S\(variant)")
        }
    }

    func testClothMaterials() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let raw = try XCTUnwrap(TableModelLoader.loadTable())
        var originals: [String:SCNMaterial] = [:]
        raw.visualNode.enumerateChildNodes { n,_ in
            for m in n.geometry?.materials ?? [] { if let name=m.name { originals[name]=m } }
        }
        for variant in 0..<3 {
            let s = try scene();lightCandidate(s);shadowCandidate(s)
            s.tableNode?.enumerateChildNodes { n,_ in
                for m in n.geometry?.materials ?? [] {
                    guard m.name == "TaiNi",let original=originals["TaiNi"] else { continue }
                    m.roughness.contents = original.roughness.contents
                    if variant >= 1 { m.normal.intensity = 0.3 }
                    if variant >= 2 { m.multiply.contents = UIColor(white:0.68,alpha:1) }
                }
            }
            try capture(s,name:"W3/C\(variant)")
        }
    }

    func testClothRefinement() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        let raw = try XCTUnwrap(TableModelLoader.loadTable())
        var originals: [String:SCNMaterial] = [:]
        raw.visualNode.enumerateChildNodes { n,_ in
            for m in n.geometry?.materials ?? [] { if let name=m.name { originals[name]=m } }
        }
        for variant in 3..<5 {
            let s = try scene();lightCandidate(s);shadowCandidate(s)
            s.tableNode?.enumerateChildNodes { n,_ in
                for m in n.geometry?.materials ?? [] {
                    if m.name == "TaiNi",let original=originals["TaiNi"] {
                        m.roughness.contents = original.roughness.contents
                        m.normal.intensity = 0.65
                        m.multiply.contents = UIColor(white:0.68,alpha:1)
                    }
                    if variant == 4, m.name?.contains("Wood") == true {
                        m.roughness.intensity = 0.75
                    }
                }
            }
            try capture(s,name:"W3/C\(variant)")
        }
    }

    func testSecondRoundHDR() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        for variant in 0..<3 {
            let s = try scene()
            materials(s) { $0.shaderModifiers = nil }
            s.lightingEnvironment.contents = MobileTableRendering.environmentURL
            s.lightingEnvironment.intensity = 0.35
            s.rootNode.enumerateChildNodes { n,_ in
                if n.light?.type == .ambient { n.light?.intensity = 120 }
            }
            if variant >= 1 { materials(s) { $0.roughness.contents = Float(0.18) } }
            if variant >= 2 { s.lightingEnvironment.intensity = 0.7 }
            try capture(s, name: "W1/H\(variant)")
        }
    }

    func testBaselineAndBallLightingAblation() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["V62_SHOT_DIR"] != nil, "Explicit v62 evidence run required")
        // Round one: each variant differs from its predecessor by one factor.
        for variant in 0..<4 {
            let s = try scene()
            if variant >= 1 { materials(s) { $0.shaderModifiers = nil } }
            if variant >= 2 {
                EnhancedEnvironment.apply(to: s)
                s.lightingEnvironment.intensity = 0.35
            }
            if variant >= 3 {
                s.rootNode.enumerateChildNodes { n,_ in
                    if n.light?.type == .ambient { n.light?.intensity = 120 }
                }
            }
            try capture(s, name: variant == 0 ? "W0/B0" : "W1/A\(variant)")
            if variant == 0 {
                var rows: [[String:Any]] = []
                s.rootNode.enumerateChildNodes { node,_ in
                    for mat in node.geometry?.materials ?? [] {
                        let properties = ["diffuse":mat.diffuse,"normal":mat.normal,"roughness":mat.roughness,"metalness":mat.metalness,"multiply":mat.multiply,"ao":mat.ambientOcclusion]
                        var row: [String:Any] = ["node":node.name ?? "", "material":mat.name ?? "", "lighting":mat.lightingModel.rawValue]
                        for (key,p) in properties {
                            row[key] = ["contents":String(describing:p.contents),"type":String(describing:type(of:p.contents as Any)),"intensity":p.intensity]
                        }
                        rows.append(row)
                    }
                }
                try JSONSerialization.data(withJSONObject: rows,options:[.prettyPrinted,.sortedKeys]).write(to:directory.appendingPathComponent("W0/materials.json"))
            }
        }
    }
}

/// Update contact uniforms after SCNAction animation, before the frame is rendered.
private final class RenderContactFrameUpdater: NSObject, SCNSceneRendererDelegate {
    private let update: () -> Void
    init(update: @escaping () -> Void) { self.update = update }
    func renderer(_ renderer: SCNSceneRenderer, didApplyAnimationsAtTime time: TimeInterval) {
        update()
    }
}

private final class ResumeFrameClock: @unchecked Sendable {
    private let lock = NSLock()
    private var stamps: [Double] = []
    func record() { lock.lock(); defer { lock.unlock() }; stamps.append(CACurrentMediaTime()) }
    func reset() { lock.lock(); defer { lock.unlock() }; stamps.removeAll(keepingCapacity: true) }
    func snapshot() -> [Double] { lock.lock(); defer { lock.unlock() }; return stamps }
}

private final class ReferenceFrameSamples: @unchecked Sendable {
    private let lock=NSLock()
    private var rows:[Int:[String:Double]]=[:]
    func set(_ id:Int,_ values:[String:Double]) {
        lock.lock();defer { lock.unlock() }
        for (key,value) in values { rows[id,default:[:]][key]=value }
    }
    func snapshot()->[[String:Double]] {
        lock.lock();defer { lock.unlock() }
        return rows.keys.sorted().compactMap { rows[$0] }
    }
}

@MainActor
private final class ReferenceFrameProbe:NSObject,MTKViewDelegate {
    let samples=ReferenceFrameSamples()
    let renderer:SCNRenderer
    let queue:MTLCommandQueue
    let scene:AngleTrainingScene
    var frame=0
    var stopAt = Double.infinity
    var lastDrawTime: Double?
    var firstDrawTime: Double?
    var mixedActivity = false
    var movesCamera = true
    var retainedContact: MobileContactOcclusion?
    var beforeRender: ((MTLCommandBuffer) -> Void)?
    var captureNextFrameURL: URL?
    var capturedFrame = false
    init(scene:AngleTrainingScene,device:MTLDevice) {
        self.scene=scene;renderer=SCNRenderer(device:device,options:nil)
        queue=device.makeCommandQueue()!
        super.init()
        renderer.scene=scene;renderer.pointOfView=scene.cameraNode
        renderer.delegate=scene.contactOcclusion;renderer.autoenablesDefaultLighting=false
    }
    func mtkView(_ view:MTKView,drawableSizeWillChange size:CGSize) {}
    func draw(in view:MTKView) {
        let start=CACurrentMediaTime()
        guard start < stopAt,
              ProcessInfo.processInfo.thermalState != .serious,
              ProcessInfo.processInfo.thermalState != .critical else { view.isPaused = true; return }
        if firstDrawTime == nil { firstDrawTime = start }
        let active = !mixedActivity || (start - firstDrawTime!).truncatingRemainder(dividingBy: 20) < 7
        if mixedActivity {
            let fps = active ? min(120, view.window?.screen.maximumFramesPerSecond ?? 60) : 30
            if view.preferredFramesPerSecond != fps { view.preferredFramesPerSecond = fps }
        }
        let dt = min(0.1, max(0, start - (lastDrawTime ?? start)))
        lastDrawTime = start
        guard let drawable=view.currentDrawable,let pass=view.currentRenderPassDescriptor,
              let command=queue.makeCommandBuffer() else { return }
        beforeRender?(command)
        let drawableReady=CACurrentMediaTime()
        let id=frame;frame+=1
        // Exercise live camera and contact-uniform updates, without changing physics.
        if active && movesCamera { scene.cameraRig?.handleObservationPan(deltaX:Float(21 * dt)) }
        if movesCamera { scene.cameraRig?.update(deltaTime:Float(dt)) }
        let encodeStart=CACurrentMediaTime()
        renderer.render(atTime:start,viewport:CGRect(origin:.zero,size:view.drawableSize),commandBuffer:command,passDescriptor:pass)
        let encodeEnd=CACurrentMediaTime()
        samples.set(id,["active":active ? 1 : 0,"frame":Double(id),"start":start,
            "cpuMS":(encodeEnd-start)*1000,"drawableAcquireMS":(drawableReady-start)*1000,
            "sceneEncodeMS":(encodeEnd-encodeStart)*1000])
        let samples=self.samples
        #if !targetEnvironment(simulator)
        // Presentation callbacks are unavailable in the simulator SDK. This probe
        // deliberately measures presentation only on physical hardware.
        drawable.addPresentedHandler { presented in samples.set(id,["presented":presented.presentedTime]) }
        #endif
        command.addCompletedHandler { done in
            samples.set(id,["gpuMS":(done.gpuEndTime-done.gpuStartTime)*1000,"gpuEnd":done.gpuEndTime,"error":done.status == .error ? 1:0])
        }
        // Explicit evidence frame only, requested after the measurement window.
        // Read the actual drawable rather than rendering a second snapshot path.
        if let url = captureNextFrameURL {
            captureNextFrameURL = nil
            let width = drawable.texture.width, height = drawable.texture.height
            let stride = ((width * 4 + 255) / 256) * 256
            if let buffer = view.device?.makeBuffer(length: stride * height, options: .storageModeShared),
               let blit = command.makeBlitCommandEncoder() {
                blit.copy(from: drawable.texture, sourceSlice: 0, sourceLevel: 0,
                          sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0),
                          sourceSize: MTLSize(width: width, height: height, depth: 1),
                          to: buffer, destinationOffset: 0, destinationBytesPerRow: stride,
                          destinationBytesPerImage: stride * height)
                blit.endEncoding()
                command.present(drawable); command.commit(); command.waitUntilCompleted()
                let data = Data(bytes: buffer.contents(), count: stride * height)
                if let provider = CGDataProvider(data: data as CFData),
                   let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                     bytesPerRow: stride, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                     bitmapInfo: CGBitmapInfo(rawValue: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue),
                     provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent),
                   let png = UIImage(cgImage: image).pngData() {
                    do { try png.write(to: url); capturedFrame = command.status == .completed }
                    catch { capturedFrame = false }
                }
                return
            }
        }
        command.present(drawable);command.commit()
    }
}

private final class ReferenceLockedFrameCount: @unchecked Sendable {
    private let lock = NSLock()
    private var total = 0
    var value: Int { lock.withLock { total } }
    func increment() { lock.withLock { total += 1 } }
}

// Explicit simulator diagnostics, never a physical-device energy benchmark.
extension RenderQualityV62Tests {
    private var dailyPerfDirectory: URL {
        #if targetEnvironment(simulator)
        return URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("build/daily-performance-20260920/expanded")
        #else
        return FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("daily-render-results")
        #endif
    }
    private func dailyPerfGate() throws {
        #if targetEnvironment(simulator)
        let gate = dailyPerfDirectory.appendingPathComponent("run-diagnostics")
        #else
        let gate = dailyPerfDirectory.deletingLastPathComponent().appendingPathComponent("run-daily-render-diagnostics")
        #endif
        try XCTSkipUnless(FileManager.default.fileExists(atPath: gate.path), "Explicit daily-clearance diagnostic run required")
        try FileManager.default.createDirectory(at: dailyPerfDirectory, withIntermediateDirectories: true)
    }
    private func writeDailyPerf(_ value: Any, _ name: String) throws {
        let data = try JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: dailyPerfDirectory.appendingPathComponent(name + ".json"))
    }

    private func dailyMemory() -> [String: Any] {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return ["status": status, "residentBytes": info.resident_size, "footprintBytes": info.phys_footprint]
    }

    func testDailySimulatorGPUAndFrameMatrix() async throws {
        try dailyPerfGate()
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let window = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow))
        let rack = RackLayout.make(.chineseEightBall, seed: 52)
        let result = BreakSimulator.breakShot(rack: rack, power: 8)
        XCTAssertTrue(result.settled)
        try writeDailyPerf(result.board.onTable.mapValues { ["x": $0.x, "y": $0.y] }, "fixed-board")
        let cases: [(String, Bool, Int, Int, Double, Bool, Double)] = [
            ("2d-30", false, 30, 4, 1, true, 10), ("2d-60", false, 60, 4, 1, true, 10),
            ("2d-120", false, 120, 4, 1, true, 10), ("3d-30", true, 30, 4, 1, true, 10),
            ("3d-60", true, 60, 4, 1, true, 10), ("3d-120", true, 120, 4, 1, true, 10),
            ("3d-aa2", true, 60, 2, 1, true, 10), ("3d-scale75", true, 60, 4, 0.75, true, 10),
            ("3d-room-off", true, 60, 4, 1, false, 10),
            ("2d-sustained", false, 60, 4, 1, true, 60), ("3d-sustained", true, 60, 4, 1, true, 60)
        ]
        for (name, is3D, fps, aa, scale, room, duration) in cases {
            guard device.supportsTextureSampleCount(aa) else {
                try writeDailyPerf(["name": name, "unsupported": "MTLDevice does not support sampleCount \(aa)"], name)
                continue
            }
            let s = try scene(mobile: true)
            s.hideAllBalls()
            for (key, point) in result.board.onTable {
                s.showBall(key: key, scenePosition: PositionPlayShotSolver.scenePoint(point, surfaceY: s.surfaceY))
            }
            let mode: AngleTrainingScene.CameraMode = is3D ? .perspective3D : .topDown2DRotated
            s.setCameraMode(mode, animated: false)
            XCTAssertEqual(s.currentCameraMode, mode)
            XCTAssertEqual(s.cameraNode.camera?.usesOrthographicProjection, !is3D)
            if !room { s.rootNode.childNode(withName: "reference_room", recursively: false)?.isHidden = true }
            s.cameraRig?.fitRotatedTable(viewSize: window.bounds.size)
            if !is3D { s.cameraRig?.applyTopDown2DRotated() }
            let view = MTKView(frame: window.bounds, device: device)
            view.colorPixelFormat = .bgra8Unorm_srgb
            view.depthStencilPixelFormat = .depth32Float_stencil8
            view.sampleCount = aa; view.framebufferOnly = false
            view.preferredFramesPerSecond = fps
            view.autoResizeDrawable = false
            view.drawableSize = CGSize(width: window.bounds.width * window.screen.scale * scale,
                                       height: window.bounds.height * window.screen.scale * scale)
            let probe = ReferenceFrameProbe(scene: s, device: device)
            probe.movesCamera = is3D
            view.delegate = probe
            window.addSubview(view)
            // Warm shader/pipeline caches outside measured samples.
            try await Task.sleep(for: .seconds(2))
            let firstFrame = probe.frame
            let start = CACurrentMediaTime()
            let startAllocated = device.currentAllocatedSize
            let memoryStart = dailyMemory()
            try await Task.sleep(for: .seconds(duration))
            view.isPaused = true
            let end = CACurrentMediaTime()
            try await Task.sleep(for: .milliseconds(500))
            let rows = probe.samples.snapshot().filter { ($0["frame"] ?? -1) >= Double(firstFrame) }
            let report: [String: Any] = ["name": name, "gpuDevice": device.name,
                "requestedFPS": fps, "screenMaximumFPS": window.screen.maximumFramesPerSecond,
                "width": view.drawableSize.width, "height": view.drawableSize.height,
                "sampleCount": aa, "room": room, "cameraMoves": is3D,
                "duration": end-start, "frames": rows, "allocatedStart": startAllocated,
                "allocatedEnd": device.currentAllocatedSize, "memoryStart": memoryStart, "memoryEnd": dailyMemory(),
                "note": "Simulator MTKView with production scene and fixed real break board. GPU command-buffer time is host GPU time; draw intervals are not presented frames. Forced continuous rendering, no full SwiftUI page or prediction loop."]
            try writeDailyPerf(report, name)
            XCTAssertGreaterThan(rows.count, 10)
            XCTAssertEqual(rows.filter { ($0["error"] ?? 0) > 0 }.count, 0)
            if name == "2d-60" || name == "3d-60" {
                let image = probe.renderer.snapshot(atTime: CACurrentMediaTime(), with: CGSize(width: 588,height: 1000), antialiasingMode: .multisampling4X)
                try XCTUnwrap(image.pngData()).write(to: dailyPerfDirectory.appendingPathComponent(name + ".png"))
            }
            view.delegate = nil; view.removeFromSuperview(); probe.renderer.scene = nil
            try await Task.sleep(for: .milliseconds(300))
        }
    }

    /// Switch between the production implementation and its exact original reference.
    private func applyMaskedDirectShadows(to scene: AngleTrainingScene, enabled: Bool = true) throws {
        let original = MobileReferenceLighting.directShadowShader(ballCount: scene.allBallNodes.count, usesMask: false)
        let masked = MobileReferenceLighting.directShadowShader(ballCount: scene.allBallNodes.count)
        var changed = 0
        scene.tableNode?.enumerateChildNodes { node, _ in
            for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                guard let source = material.shaderModifiers?[.surface] else { continue }
                let from = enabled ? original : masked
                let to = enabled ? masked : original
                guard source.contains(from) || source.contains(to) else { XCTFail("Production shadow program missing"); continue }
                material.shaderModifiers?[.surface] = source.contains(from) ? source.replacingOccurrences(of: from, with: to) : source
                changed += 1
            }
        }
        XCTAssertGreaterThan(changed, 0)
    }

    /// Compute the fixed GGX sample constants once on the same Metal device.
    /// Candidate only: retain the exact per-pixel basis, visibility and 64 samples.
    private func applyCachedReflectionSamples(to scene: AngleTrainingScene) throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let library = try device.makeLibrary(source: """
        #include <metal_stdlib>
        using namespace metal;
        kernel void samples(device float4 *out [[buffer(0)]], constant float &roughness [[buffer(1)]], uint i [[thread_position_in_grid]]) {
            if(i>=64) return;
            float alpha=roughness*roughness;float a2=alpha*alpha;
            float u=(float(i)+0.5)/64.0;
            float phi=6.2831853*fract(float(i)*0.61803398875);
            float ct=sqrt((1.0-u)/(1.0+(a2-1.0)*u));
            float st=sqrt(max(0.0,1.0-ct*ct));
            out[i]=float4(cos(phi),sin(phi),ct,st);
        }
        """, options: nil)
        let pipeline = try device.makeComputePipelineState(function: XCTUnwrap(library.makeFunction(name: "samples")))
        let queue = try XCTUnwrap(device.makeCommandQueue())
        let pattern = try NSRegularExpression(pattern: #"float roughness=([0-9.]+);"#)
        var cache: [String: NSData] = [:]
        var changed = 0
        var unique = Set<ObjectIdentifier>()
        var materials: [SCNMaterial] = []
        for ball in scene.allBallNodes.values {
            ball.enumerateHierarchy { node, _ in
                for m in node.geometry?.materials ?? [] where unique.insert(ObjectIdentifier(m)).inserted { materials.append(m) }
            }
        }
        for material in materials {
            guard let source = material.shaderModifiers?[.surface], source.contains("float phi=6.2831853*") else { continue }
            let match = try XCTUnwrap(pattern.firstMatch(in: source, range: NSRange(source.startIndex..., in: source)))
            let key = String(source[try XCTUnwrap(Range(match.range(at: 1), in: source))])
            if cache[key] == nil {
                var roughness = try XCTUnwrap(Float(key))
                let buffer = try XCTUnwrap(device.makeBuffer(length: 64*16, options: .storageModeShared))
                let command = try XCTUnwrap(queue.makeCommandBuffer())
                let encoder = try XCTUnwrap(command.makeComputeCommandEncoder())
                encoder.setComputePipelineState(pipeline); encoder.setBuffer(buffer, offset: 0, index: 0)
                encoder.setBytes(&roughness, length: MemoryLayout<Float>.size, index: 1)
                encoder.dispatchThreads(MTLSize(width: 64, height: 1, depth: 1), threadsPerThreadgroup: MTLSize(width: 32, height: 1, depth: 1))
                encoder.endEncoding(); command.commit(); command.waitUntilCompleted()
                XCTAssertEqual(command.status, .completed)
                cache[key] = NSData(bytes: buffer.contents(), length: 64*16)
            }
            let expression = #"float u=\(float\(i\)\+0.5\)/64.0;\s*float phi=6.2831853\*fract\(float\(i\)\*0.61803398875\);\s*float ct=sqrt\(\(1.0-u\)/\(1.0\+\(a2-1.0\)\*u\)\);\s*float st=sqrt\(max\(0.0,1.0-ct\*ct\)\);"#
            var next = source.replacingOccurrences(of: expression, with: "float4 sample=reflectionSamples.values[i];float ct=sample.z;float st=sample.w;", options: .regularExpression)
            XCTAssertNotEqual(next, source)
            next = next.replacingOccurrences(of: "cos(phi)*st", with: "sample.x*st").replacingOccurrences(of: "sin(phi)*st", with: "sample.y*st")
            // Older SceneKit has only 14 constant-buffer slots. Pack the existing
            // nine SH arguments with the sample table rather than adding a slot.
            let combined = NSMutableData(data: try XCTUnwrap(cache[key]) as Data)
            var fields = "", aliases = ""
            for index in 0..<9 {
                next = next.replacingOccurrences(of: "float3 roomSH\(index);\n", with: "")
                fields += "float4 sh\(index);\n"
                aliases += "float3 roomSH\(index)=reflectionSamples.sh\(index).xyz;\n"
                let value = try XCTUnwrap(material.value(forKey: "roomSH\(index)") as? NSValue).scnVector3Value
                var vector = SIMD4<Float>(value.x, value.y, value.z, 0)
                withUnsafeBytes(of: &vector) { combined.append($0.baseAddress!, length: $0.count) }
            }
            let declaration = "#pragma declaration\nstruct ReflectionSamples {float4 values[64];\n" + fields + "};\n#pragma arguments\nReflectionSamples reflectionSamples;\n"
            next = next.replacingOccurrences(of: "#pragma body", with: "#pragma body\n" + aliases)
            material.shaderModifiers?[.surface] = declaration + next
            material.setValue(combined.copy() as! NSData, forKey: "reflectionSamples")
            changed += 1
        }
        XCTAssertGreaterThan(changed, 0)
    }

    func testCombinedCachedShaderEquivalence() throws {
        try compareDailyShadowImages(cachesBlockerGeometry: true, cachesReflectionSamples: true)
    }

    func testDailyCachedReflectionEquivalence() throws {
        try compareDailyShadowImages(cachesReflectionSamples: true)
    }

    /// Candidate remains test-only until image equivalence and device benefit pass.
    private func applyCachedBlockerGeometry(to scene: AngleTrainingScene) throws {
        var changed = 0
        scene.tableNode?.enumerateChildNodes { node, _ in
            for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                guard let source = m.shaderModifiers?[.surface] else { continue }
                let old = "float3 center=float3(shadowBall.x,0.8+shadowBall.z,shadowBall.y);\n    float3 toCenter=center-p;float t=dot(toCenter,l);\n    float perpendicular2=dot(toCenter,toCenter)-t*t;"
                // Match independent of source indentation, but require the exact operation sequence.
                let expression = #"float3 center=float3\(shadowBall.x,0.8\+shadowBall.z,shadowBall.y\);\s*float3 toCenter=center-p;float t=dot\(toCenter,l\);\s*float perpendicular2=dot\(toCenter,toCenter\)-t\*t;"#
                let replacement = "float3 toCenter=shadowGeometry[shadowIndex].xyz;float t=dot(toCenter,l);float perpendicular2=shadowGeometry[shadowIndex].w-t*t;"
                var program = source.replacingOccurrences(of: expression, with: replacement, options: .regularExpression)
                XCTAssertNotEqual(program, source, "Masked blocker calculation must be found: \(old)")
                let precompute = """
                float4 shadowGeometry[\(scene.allBallNodes.count)];
                uint geometryRemaining=shadowMask;
                while(geometryRemaining!=0u) {
                    uint index=ctz(geometryRemaining);geometryRemaining &= geometryRemaining-1u;
                    float4 ball=shadowBalls[index];
                    float3 center=float3(ball.x,0.8+ball.z,ball.y);
                    float3 toCenter=center-p;
                    shadowGeometry[index]=float4(toCenter,dot(toCenter,toCenter));
                }
                """
                program = program.replacingOccurrences(of: "for(int panel=0;", with: precompute + "\nfor(int panel=0;")
                m.shaderModifiers?[.surface] = program; changed += 1
            }
        }
        XCTAssertGreaterThan(changed, 0)
    }

    func testDailyCachedBlockerGeometryEquivalence() throws {
        try compareDailyShadowImages(cachesBlockerGeometry: true)
    }

    func testDailyShadowMaskEquivalence() throws {
        try compareDailyShadowImages()
    }

    func testDailyContactPackingEquivalence() throws {
        try compareDailyShadowImages(comparesContactPacking: true)
    }

    /// Diagnostic only: quantify whether native cloth PBR is actually redundant.
    func testDailyClothPBRContribution() throws {
        try compareDailyShadowImages(disablesNativePBR: true)
    }

    private func compareDailyShadowImages(disablesNativePBR: Bool = false, comparesContactPacking: Bool = false, cachesBlockerGeometry: Bool = false, cachesReflectionSamples: Bool = false) throws {
        try dailyPerfGate()
        let s = try scene(mobile: true)
        let rack = RackLayout.make(.chineseEightBall, seed: 52)
        let result = BreakSimulator.breakShot(rack: rack, power: 8)
        s.hideAllBalls()
        for (key, point) in result.board.onTable {
            s.showBall(key: key, scenePosition: PositionPlayShotSolver.scenePoint(point, surfaceY: s.surfaceY))
        }
        try applyMaskedDirectShadows(to: s, enabled: cachesBlockerGeometry || cachesReflectionSamples)
        var materials: [SCNMaterial] = []
        s.tableNode?.enumerateChildNodes { node, _ in
            materials += (node.geometry?.materials ?? []).filter { $0.name == "TaiNi" }
        }
        if cachesReflectionSamples {
            var unique = Set(materials.map(ObjectIdentifier.init))
            for ball in s.allBallNodes.values {
                ball.enumerateHierarchy { node, _ in
                    for m in node.geometry?.materials ?? [] where unique.insert(ObjectIdentifier(m)).inserted { materials.append(m) }
                }
            }
        }
        let originalLighting = materials.map { $0.lightingModel }
        let original = materials.map { $0.shaderModifiers }
        var legacyContact: MobileContactOcclusion?
        var legacyPrograms = original
        if comparesContactPacking {
            legacyContact = MobileContactOcclusion(scene: s, batchesUniforms: false)
            let packed = MobileContactOcclusion.uniformDeclarations(ballCount: s.allBallNodes.count, batched: true)
            let unpacked = MobileContactOcclusion.uniformDeclarations(ballCount: s.allBallNodes.count, batched: false)
            legacyPrograms = original.map { program in
                var result = program
                result?[.surface] = program?[.surface]?.replacingOccurrences(of: packed, with: unpacked)
                    .replacingOccurrences(of: "contactUniforms.contactGroup", with: "contactGroup")
                return result
            }
        }
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = s; renderer.pointOfView = s.cameraNode; renderer.delegate = s.contactOcclusion
        let ballPositions = s.allBallNodes.mapValues { $0.position }
        let tablePosition = s.tableNode?.position ?? SCNVector3Zero
        for (name, mode) in [("2d", AngleTrainingScene.CameraMode.topDown2DRotated), ("3d", .perspective3D),
                             ("zoom", .topDown2DRotated), ("raised", .perspective3D),
                             ("below-bed", .perspective3D), ("overlap", .topDown2DRotated)] {
            for (key, point) in ballPositions { s.allBallNodes[key]?.position = point }
            s.tableNode?.position = tablePosition
            s.setCameraMode(mode, animated: false)
            s.cameraRig?.fitRotatedTable(viewSize: CGSize(width: 588, height: 1000))
            if mode != .perspective3D { s.cameraRig?.applyTopDown2DRotated() }
            if name == "zoom" { s.cameraNode.camera?.orthographicScale = 0.4 }
            if name == "raised" { s.cueBallNode?.position.y += 0.7 }
            if name == "below-bed" { s.tableNode?.position.y -= 0.15 }
            if name == "overlap" {
                for (i, key) in s.allBallNodes.keys.sorted().enumerated() {
                    s.allBallNodes[key]?.position = SCNVector3(Float(i % 4)*0.045, s.surfaceY + AngleSceneCalculator.ballRadius, Float(i/4)*0.045)
                }
            }
            // Static-image comparison starts only after unchanged geometry has
            // produced two identical originals. Initial SceneKit resource/LOD
            // preparation can otherwise change untouched rail-edge pixels.
            for (m, program) in zip(materials, comparesContactPacking ? legacyPrograms : original) { m.shaderModifiers = program }
            renderer.delegate = comparesContactPacking ? legacyContact : s.contactOcclusion
            SCNTransaction.flush()
            var prior: Data?
            var stable = false
            for _ in 0..<8 {
                let png = try XCTUnwrap(renderer.snapshot(atTime: 1, with: CGSize(width: 1176, height: 2000), antialiasingMode: .multisampling4X).pngData())
                if png == prior { stable = true; break }
                prior = png
            }
            XCTAssertTrue(stable, "Static original must settle before comparing algorithms")
            var images: [Data] = []
            for variant in 0..<3 {
                let packedVariant = !comparesContactPacking || variant == 1
                for (m, program) in zip(materials, packedVariant ? original : legacyPrograms) { m.shaderModifiers = program }
                renderer.delegate = packedVariant ? s.contactOcclusion : legacyContact
                if variant == 1 && !comparesContactPacking {
                    if cachesReflectionSamples {
                        try applyCachedReflectionSamples(to: s)
                        if cachesBlockerGeometry { try applyCachedBlockerGeometry(to: s) }
                    }
                    else if cachesBlockerGeometry { try applyCachedBlockerGeometry(to: s) }
                    else { try applyMaskedDirectShadows(to: s) }
                }
                for (m, lighting) in zip(materials, originalLighting) { m.lightingModel = disablesNativePBR && variant == 1 ? .constant : lighting }
                SCNTransaction.flush()
                _ = renderer.snapshot(atTime: 1, with: CGSize(width: 1176, height: 2000), antialiasingMode: .multisampling4X)
                let image = renderer.snapshot(atTime: 1, with: CGSize(width: 1176, height: 2000), antialiasingMode: .multisampling4X)
                let png = try XCTUnwrap(image.pngData())
                images.append(png)
                try png.write(to: dailyPerfDirectory.appendingPathComponent("\(cachesReflectionSamples ? (cachesBlockerGeometry ? "cached-combined" : "cached-reflection") : (cachesBlockerGeometry ? "cached-geometry" : (comparesContactPacking ? "contact-packing" : (disablesNativePBR ? "pbr" : "mask"))))-\(name)-\(variant).png"))
            }
            XCTAssertEqual(images[0], images[2], "Original baseline must be stable")
            if disablesNativePBR {
                print("CLOTH_PBR_CONTRIBUTION pose=\(name) identical=\(images[0] == images[1])")
            } else {
                XCTAssertEqual(images[0], images[1], "Equivalent loop must preserve every rendered pixel")
            }
        }
    }

    func testDailyPreviewReuseEquivalence() throws {
        try dailyPerfGate()
        let s = try scene(mobile: true)
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = s; renderer.pointOfView = s.cameraNode; renderer.delegate = s.contactOcclusion
        let lines: [AimCloseupSegment] = [
            .init(start: CGPoint(x: -0.5, y: -0.1), end: CGPoint(x: 0.35, y: 0.12)),
            .init(start: CGPoint(x: -0.5, y: -0.1), end: CGPoint(x: 1.4, y: 0.7)),
            .init(start: CGPoint(x: -1.4, y: -0.62), end: CGPoint(x: 1.4, y: -0.62)),
            .init(start: CGPoint(x: 5, y: 5), end: CGPoint(x: 6, y: 6))]
        func snapshot() throws -> Data {
            SCNTransaction.flush()
            return try XCTUnwrap(renderer.snapshot(atTime: 1, with: CGSize(width: 588, height: 1000), antialiasingMode: .multisampling4X).pngData())
        }
        for (modeIndex, mode) in [AngleTrainingScene.CameraMode.topDown2DRotated, .perspective3D].enumerated() {
            s.setCameraMode(mode, animated: false)
            s.cameraRig?.fitRotatedTable(viewSize: CGSize(width: 588, height: 1000))
            if mode != .perspective3D { s.cameraRig?.applyTopDown2DRotated() }
            for (index, line) in lines.enumerated() {
                s.hideAllVisualization()
                let y = s.surfaceY + AngleSceneCalculator.ballRadius
                let a = SCNVector3(Float(line.start.x), y, Float(line.start.y))
                let b = SCNVector3(Float(line.end.x), y, Float(line.end.y))
                let oldSolid = s.addLine(from: a, to: b, color: .white, radius: TrajectoryStyle.aimRadius, placement: .table)
                let oldDash = s.addDashedLine(from: a, to: b, color: IdealObjectDirection.color, radius: 0.002,
                    dash: TrajectoryStyle.hintDash, gap: TrajectoryStyle.hintGap, placement: .table)
                var before = try snapshot()
                var stable = false
                for _ in 0..<8 {
                    let next = try snapshot()
                    if next == before { stable = true; break }
                    before = next
                }
                XCTAssertTrue(stable)
                oldSolid.removeFromParentNode(); oldDash.removeFromParentNode()
                _ = s.setFreeAimPreviewLine(line)
                _ = s.setIdealObjectLine(line)
                _ = try snapshot()
                let after = try snapshot()
                XCTAssertEqual(before, after, "Cached preview must preserve clipped geometry and rendering")
                try before.write(to: dailyPerfDirectory.appendingPathComponent("preview-\(modeIndex)-\(index)-before.png"))
                try after.write(to: dailyPerfDirectory.appendingPathComponent("preview-\(modeIndex)-\(index)-after.png"))
            }
        }
    }

    func testDailyShadowMaskWarmPair() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, warmPair: true, loopComparison: true)
    }

    func testDailyContactPackingWarmPair() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, warmPair: true, packingComparison: true)
    }

    func testDailyRenderAblations() async throws {
        try await measureDailyRenderAblations(samplingComparison: false)
    }

    /// Exploratory warm comparison, separate from cold-device acceptance.
    func testDailyShadowSamplingWarmPair() async throws {
        try await measureDailyRenderAblations(samplingComparison: true, warmPair: true)
    }

    /// Diagnostic-only cost isolation. No altered shader is installed by the app.
    func testDaily3DRenderCostIsolation() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, warmPair: true, costIsolation3D: true)
    }

    private func applySamplingVariant(to scene: AngleTrainingScene, shadow: Bool, reflection: Bool) throws {
        var clothCount = 0, ballCount = 0
        var unique = Set<ObjectIdentifier>()
        scene.rootNode.enumerateHierarchy { node, _ in
            for material in node.geometry?.materials ?? [] where unique.insert(ObjectIdentifier(material)).inserted {
                guard var source = material.shaderModifiers?[.surface] else { continue }
                if shadow && material.name == "TaiNi" {
                    XCTAssertTrue(source.contains("int samplesX=shadowPossible?8:2;"))
                    source = MobileReferenceLighting.samplingShader(source, profile: .reducedShadows)
                    clothCount += 1
                }
                if reflection && source.contains("for(int i=0;i<64;++i)") {
                    source = MobileReferenceLighting.samplingShader(source, profile: .reducedReflections)
                    ballCount += 1
                }
                material.shaderModifiers?[.surface] = source
            }
        }
        if shadow { XCTAssertGreaterThan(clothCount, 0) }
        if reflection { XCTAssertGreaterThan(ballCount, 0) }
    }

    func testBalancedSamplingVisuals() throws {
        try dailyPerfGate()
        for (pose, mode) in [("2d", AngleTrainingScene.CameraMode.topDown2DRotated), ("3d", .perspective3D), ("closeup", .perspective3D)] {
            for variant in ["original", "shadow", "reflection", "balanced"] {
                let s = try scene(mobile: true)
                s.setCameraMode(mode, animated: false)
                if mode == .topDown2DRotated { s.cameraRig?.applyTopDown2DRotated() }
                try applySamplingVariant(to: s, shadow: variant == "shadow" || variant == "balanced", reflection: variant == "reflection" || variant == "balanced")
                let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
                renderer.scene = s; renderer.pointOfView = s.cameraNode; renderer.delegate = s.contactOcclusion
                let ball = try XCTUnwrap(s.cueBallNode)
                if pose == "closeup" {
                    s.cameraNode.position = SCNVector3(-0.45, s.surfaceY + 0.28, 0.6)
                    s.cameraNode.look(at: SCNVector3(-0.40, s.surfaceY + 0.028575, 0))
                    s.allBallNodes["_3"]?.position = SCNVector3(-0.35, s.surfaceY + 0.028575, 0.04)
                }
                let start = ball.position
                for frame in 0..<12 {
                    ball.position = SCNVector3(start.x + Float(frame)*0.012, start.y, start.z)
                    SCNTransaction.flush()
                    let shot = renderer.snapshot(atTime: Double(frame)/60, with: CGSize(width: 600, height: 1000), antialiasingMode: .multisampling4X)
                    let data = try XCTUnwrap(shot.pngData())
                    try data.write(to: dailyPerfDirectory.appendingPathComponent("balanced-\(pose)-\(variant)-\(frame).png"))
                }
            }
        }
    }

    func testBalancedSampling3DCost() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, warmPair: true, balancedMode: 3)
    }

    func testBalancedSampling2DCost() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, warmPair: true, balancedMode: 2)
    }

    func testDailyShaderCandidatesWarmPair() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, warmPair: true, shaderCandidates: true)
    }

    func testDailyCompleteGPUCostAudit() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, warmPair: true, completeAudit: true)
    }

    private func measureDailyRenderAblations(samplingComparison: Bool, warmPair: Bool = false, loopComparison: Bool = false, packingComparison: Bool = false, costIsolation3D: Bool = false, completeAudit: Bool = false, shaderCandidates: Bool = false, balancedMode: Int = 0, specializedMode: Int = 0, reflectionBreakdown: Bool = false, localShadowPrototype: Bool = false, costAttribution: Bool = false, coverageOnly: Bool = false, rankingMode: Int = 0, specializedProfiles: [String]? = nil, combinedClothAudit: Bool = false, clothCandidateComparison: Bool = false) async throws {
        try dailyPerfGate()
        #if targetEnvironment(simulator)
        let executionEnvironment = "simulator"
        #else
        let executionEnvironment = "physical-device"
        #endif
        let outputPrefix = clothCandidateComparison ? "ab-rs-candidate-" : combinedClothAudit ? "ab-rs-cloth-" : ""
        for file in try FileManager.default.contentsOfDirectory(at: dailyPerfDirectory, includingPropertiesForKeys: nil)
            where file.lastPathComponent.hasPrefix(combinedClothAudit ? outputPrefix : specializedMode > 0 ? "ab-specialized-\(specializedMode)d-" : "ab-") {
            try FileManager.default.removeItem(at: file)
        }
        #if !targetEnvironment(simulator)
        try FileManager.default.removeItem(at: dailyPerfDirectory.deletingLastPathComponent().appendingPathComponent("run-daily-render-diagnostics"))
        var cooling: [[String: Any]] = []
        for _ in 0..<((warmPair && !completeAudit && balancedMode == 0 && specializedMode == 0) ? 1 : 18) {
            let state = ProcessInfo.processInfo.thermalState
            cooling.append(["time": Date().timeIntervalSince1970, "thermal": state.rawValue])
            if state == .nominal || (warmPair && !completeAudit && balancedMode == 0 && specializedMode == 0) { break }
            try await Task.sleep(for: .seconds(5))
        }
        try writeDailyPerf(cooling, "preflight-thermal")
        try XCTSkipUnless((warmPair && !completeAudit && balancedMode == 0 && specializedMode == 0) ? ProcessInfo.processInfo.thermalState.rawValue < 2 : ProcessInfo.processInfo.thermalState == .nominal, "Thermal precondition not met")
        #endif
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let window = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow))
        let rack = RackLayout.make(.chineseEightBall, seed: 52)
        let result = BreakSimulator.breakShot(rack: rack, power: 8)
        XCTAssertTrue(result.settled)
        try writeDailyPerf(result.board.onTable.mapValues { ["x": $0.x, "y": $0.y] }, "fixed-board")
        let specializedOrder = coverageOnly ? ["A"] : costAttribution ? ["A","R","A","G","A","C","A","L","A","L","A","C","A","G","A","R","A"] : localShadowPrototype ? ["A","S","A","L","A","L","A","S","A"] : reflectionBreakdown ? ["A","E","A","EL","A","R","A","R","A","EL","A","E","A"] : ["A","R","A","S","A","RS","A","RS","A","S","A","R","A"]
        let rankingOrder = clothCandidateComparison ? ["base-0", "candidate-1", "base-1", "candidate-2", "base-2"] : combinedClothAudit ? ["base-0", "cloth-pbr-off", "base-1", "cloth-shader-off", "base-2"] : ["base-0", "direct-shadow-off", "base-1", "reflection-off", "base-2", "ball-native", "base-3", "cloth-shader-off", "base-4", "contact-off", "base-5", "native-shadow-off", "base-6", "room-off", "base-7", "aa1", "base-8", "scale75", "base-9"]
        let cases: [(String, Bool, Int, Int, Double, Bool, Double)] = rankingMode > 0 ? rankingOrder.map {
            ("ab-audit-" + $0, rankingMode == 3, 60, $0 == "aa1" ? 1 : 4, $0 == "scale75" ? 0.75 : 1, $0 != "room-off", 2)
        } : specializedMode > 0 ? (specializedProfiles ?? specializedOrder).enumerated().map {
            ("ab-specialized-\(specializedMode)d-\($0.offset)-\($0.element)", specializedMode == 3, 60, 4, 1, true, localShadowPrototype ? 4 : 2)
        } : balancedMode > 0 ? [
            ("ab-balanced-base-a", balancedMode == 3, 60, 4, 1, true, 2),
            ("ab-balanced-shadow", balancedMode == 3, 60, 4, 1, true, 2),
            ("ab-balanced-base-b", balancedMode == 3, 60, 4, 1, true, 2),
            ("ab-balanced-reflection", balancedMode == 3, 60, 4, 1, true, 2),
            ("ab-balanced-base-c", balancedMode == 3, 60, 4, 1, true, 2),
            ("ab-balanced-both", balancedMode == 3, 60, 4, 1, true, 2),
            ("ab-balanced-base-d", balancedMode == 3, 60, 4, 1, true, 2)
        ] : shaderCandidates ? [
            ("ab-shader-old-2d-a", false, 60, 4, 1, true, 2),
            ("ab-shader-new-2d-a", false, 60, 4, 1, true, 2),
            ("ab-shader-new-2d-b", false, 60, 4, 1, true, 2),
            ("ab-shader-old-2d-b", false, 60, 4, 1, true, 2),
            ("ab-shader-old-3d-a", true, 60, 4, 1, true, 2),
            ("ab-shader-new-3d-a", true, 60, 4, 1, true, 2),
            ("ab-shader-new-3d-b", true, 60, 4, 1, true, 2),
            ("ab-shader-old-3d-b", true, 60, 4, 1, true, 2)
        ] : completeAudit ? [
            ("ab-audit-base-a", true, 60, 4, 1, true, 2),
            ("ab-audit-reflection-off", true, 60, 4, 1, true, 2),
            ("ab-audit-base-b", true, 60, 4, 1, true, 2),
            ("ab-audit-cloth-pbr-off", true, 60, 4, 1, true, 2),
            ("ab-audit-base-c", true, 60, 4, 1, true, 2),
            ("ab-audit-contact-off", true, 60, 4, 1, true, 2),
            ("ab-audit-base-d", true, 60, 4, 1, true, 2),
            ("ab-audit-native-shadow-off", true, 60, 4, 1, true, 2),
            ("ab-audit-base-e", true, 60, 4, 1, true, 2),
            ("ab-audit-room-off", true, 60, 4, 1, false, 2),
            ("ab-audit-base-f", true, 60, 4, 1, true, 2),
            ("ab-audit-aa1", true, 60, 1, 1, true, 2),
            ("ab-audit-base-g", true, 60, 4, 1, true, 2),
            ("ab-audit-scale75", true, 60, 4, 0.75, true, 2),
            ("ab-audit-base-h", true, 60, 4, 1, true, 2),
            ("ab-audit-cached-geometry-a", true, 60, 4, 1, true, 2),
            ("ab-audit-cached-geometry-b", true, 60, 4, 1, true, 2),
            ("ab-audit-base-i", true, 60, 4, 1, true, 2)
        ] : costIsolation3D ? [
            ("ab-3d-base-a", true, 60, 4, 1, true, 2),
            ("ab-3d-no-direct-shadow", true, 60, 4, 1, true, 2),
            ("ab-3d-base-b", true, 60, 4, 1, true, 2),
            ("ab-3d-ball-native", true, 60, 4, 1, true, 2),
            ("ab-3d-base-c", true, 60, 4, 1, true, 2),
            ("ab-3d-room-off", true, 60, 4, 1, false, 2),
            ("ab-3d-base-d", true, 60, 4, 1, true, 2)
        ] : packingComparison ? [
            ("ab-contact-legacy-2d-a", false, 60, 4, 1, true, 2),
            ("ab-contact-packed-2d-a", false, 60, 4, 1, true, 2),
            ("ab-contact-packed-2d-b", false, 60, 4, 1, true, 2),
            ("ab-contact-legacy-2d-b", false, 60, 4, 1, true, 2),
            ("ab-contact-legacy-3d-a", true, 60, 4, 1, true, 2),
            ("ab-contact-packed-3d-a", true, 60, 4, 1, true, 2),
            ("ab-contact-packed-3d-b", true, 60, 4, 1, true, 2),
            ("ab-contact-legacy-3d-b", true, 60, 4, 1, true, 2)
        ] : loopComparison ? [
            ("ab-mask-2d", false, 60, 4, 1, true, 2),
            ("ab-original-2d", false, 60, 4, 1, true, 2),
            ("ab-mask-3d", true, 60, 4, 1, true, 2),
            ("ab-original-3d", true, 60, 4, 1, true, 2)
        ] : samplingComparison ? [
            ("ab-shadow-8x2", false, 60, 4, 1, true, 2),
            ("ab-shadow-4x2", false, 60, 4, 1, true, 2),
            ("ab-shadow-original", false, 60, 4, 1, true, 2)
        ] : [
            ("ab-base", false, 60, 4, 1, true, 4),
            ("ab-no-direct-shadow", false, 60, 4, 1, true, 4),
            ("ab-cloth-native", false, 60, 4, 1, true, 4),
            ("ab-ball-native", false, 60, 4, 1, true, 4),
            ("ab-aa2", false, 60, 2, 1, true, 4),
            ("ab-scale75", false, 60, 4, 0.75, true, 4),
            ("ab-room-off", false, 60, 4, 1, false, 4),
            ("ab-base-repeat", false, 60, 4, 1, true, 4)
        ]
        for (name, is3D, fps, aa, scale, room, duration) in cases {
            let outputName = combinedClothAudit ? name.replacingOccurrences(of: "ab-audit-", with: outputPrefix) : name
            guard ProcessInfo.processInfo.thermalState.rawValue < 2 else {
                try writeDailyPerf(["stoppedBefore": name, "thermal": ProcessInfo.processInfo.thermalState.rawValue], "ab-stopped")
                XCTFail("Stopped diagnostic at severe thermal state")
                return
            }
            guard device.supportsTextureSampleCount(aa) else {
                try writeDailyPerf(["name": name, "unsupported": "MTLDevice does not support sampleCount \(aa)"], name)
                continue
            }
            let thermalStart = ProcessInfo.processInfo.thermalState.rawValue
            let candidateEnabled = clothCandidateComparison && name.contains("candidate-")
            let s = try scene(mobile: true, profile: combinedClothAudit ? .combined : nil, clothPrototype: candidateEnabled)
            if candidateEnabled { try requireClothPrototype(s) }
            s.hideAllBalls()
            for (key, point) in result.board.onTable {
                s.showBall(key: key, scenePosition: PositionPlayShotSolver.scenePoint(point, surfaceY: s.surfaceY))
            }
            if localShadowPrototype {
                s.hideAllBalls()
                s.showBall(key: PositionPlayBall.cueKey, scenePosition: SCNVector3(0, s.surfaceY + AngleSceneCalculator.ballRadius, 0))
                XCTAssertEqual(s.visibleBalls().count, 1)
                XCTAssertNotNil(s.visibleBalls()[PositionPlayBall.cueKey])
            }
            var localField: DiagnosticLocalShadowField?
            if !combinedClothAudit { try applyMaskedDirectShadows(to: s, enabled: specializedMode > 0 || balancedMode > 0 || shaderCandidates || completeAudit || costIsolation3D || packingComparison || (loopComparison && name.hasPrefix("ab-mask-"))) }
            if specializedMode > 0 {
                let label = String(name.split(separator:"-").last!)
                let profile=try XCTUnwrap(MobileReferenceLighting.SpecializedProfile(rawValue: ["E", "EL"].contains(label) ? "R" : (["L", "C"].contains(label) ? "S" : (label == "G" ? "A" : label))))
                if profile.usesReflection {try applySpecializedReflection(to:s)}
                if profile.usesShadow {try applySpecializedShadow(to:s)}
                if ["L", "C", "G"].contains(label) {
                    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
                    let field = try DiagnosticLocalShadowField(device: device, root: root.appendingPathComponent("build/daily-specialized-20260921/correction/local-lut"))
                    localField = field
                    try field.prepare(device: device)
                    var seen = Set<ObjectIdentifier>()
                    s.tableNode?.enumerateHierarchy { node, _ in
                        for material in node.geometry?.materials ?? [] where label != "G" && material.name == "TaiNi" && seen.insert(ObjectIdentifier(material)).inserted {
                            guard var source = material.shaderModifiers?[.surface], let arguments = source.range(of: "#pragma arguments") else { XCTFail("Missing cloth arguments"); continue }
                            source.insert(contentsOf: "\ntexture2d<float> localVisibility;", at: arguments.upperBound)
                            source = source.replacingOccurrences(of: "visibility=1.0;", with: "visibility=1.0;\nconstexpr sampler localSampler(coord::normalized,address::clamp_to_edge,filter::linear);\nvisibility=localVisibility.sample(localSampler,float2(p.x/2.54+0.5,0.5-p.z/1.27))[panel];")
                            source = source.replacingOccurrences(of: #"visibility \*= 1.0-v2SphereBlocked\([^;]+;"#, with: "", options: .regularExpression)
                            XCTAssertFalse(source.contains("visibility *= 1.0-v2SphereBlocked"))
                            material.shaderModifiers?[.surface] = source
                            material.setValue(SCNMaterialProperty(contents: field.texture), forKey: "localVisibility")
                        }
                    }
                }
                if label == "E" || label == "EL" {
                    for ball in s.allBallNodes.values { ball.enumerateHierarchy { node, _ in
                        for material in node.geometry?.materials ?? [] {
                            guard var shader = material.shaderModifiers?[.surface], shader.contains("// v2SplitSum") else { continue }
                            if label == "E" {
                                let call = "v2FilteredReflection(filteredRoom,reflected,p,center,clothRadiance,roughness,roomFloor,clothWeight)"
                                XCTAssertTrue(shader.contains(call))
                                shader = shader.replacingOccurrences(of: call, with: "v62Room(filteredRoom,reflected,roughness*float(filteredRoom.get_num_mip_levels()-1))")
                            } else if let begin = shader.range(of: "float3 v2FilteredReflection("),
                                      let loop = shader.range(of: "for(int panel=0;", range: begin.upperBound..<shader.endIndex),
                                      let end = shader.range(of: "return result;", range: loop.upperBound..<shader.endIndex) {
                                shader.removeSubrange(loop.lowerBound..<end.lowerBound)
                            } else { XCTFail("Filtered local reflection function missing") }
                            material.shaderModifiers?[.surface] = shader
                        }
                    } }
                }
            }
            if balancedMode > 0 {
                try applySamplingVariant(to: s, shadow: name == "ab-balanced-shadow" || name == "ab-balanced-both", reflection: name == "ab-balanced-reflection" || name == "ab-balanced-both")
            }
            var legacyContact: MobileContactOcclusion?
            if packingComparison && name.hasPrefix("ab-contact-legacy-") {
                var entries: [(SCNMaterial, [SCNShaderModifierEntryPoint: String]?)] = []
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                        entries.append((material, material.shaderModifiers))
                    }
                }
                legacyContact = MobileContactOcclusion(scene: s, batchesUniforms: false)
                let packed = MobileContactOcclusion.uniformDeclarations(ballCount: s.allBallNodes.count, batched: true)
                let legacy = MobileContactOcclusion.uniformDeclarations(ballCount: s.allBallNodes.count, batched: false)
                for (material, program) in entries {
                    var restored = program
                    restored?[.surface] = program?[.surface]?.replacingOccurrences(of: packed, with: legacy)
                        .replacingOccurrences(of: "contactUniforms.contactGroup", with: "contactGroup")
                    material.shaderModifiers = restored
                }
            }
            if packingComparison {
                // Synthetic contact-update workload: one visible ball per group,
                // X-Z horizontal plane in metres. No physics trajectory is changed.
                let balls = s.allBallNodes.sorted { $0.key < $1.key }.map(\.value)
                for base in stride(from: 0, to: balls.count, by: 4) {
                    if let ball = balls[base..<min(base + 4, balls.count)].first(where: { !$0.isHidden }) {
                        ball.runAction(.repeatForever(.sequence([
                            .moveBy(x: 0.04, y: 0, z: 0, duration: 0.5),
                            .moveBy(x: -0.04, y: 0, z: 0, duration: 0.5)
                        ])), forKey: "contact-packing-diagnostic", completionHandler: nil)
                    }
                }
            }
            if combinedClothAudit {
                var balls = [String](), cloth = [String]()
                var seen = Set<ObjectIdentifier>()
                s.rootNode.enumerateHierarchy { node, _ in
                    for m in node.geometry?.materials ?? [] where seen.insert(ObjectIdentifier(m)).inserted {
                        guard let source = m.shaderModifiers?[.surface] else { continue }
                        if source.contains("roomReflection") { balls.append(source) }
                        if m.name == "TaiNi" { cloth.append(source) }
                    }
                }
                guard s.renderingProfile == .combined, !balls.isEmpty, !cloth.isEmpty,
                      balls.allSatisfy({ $0.contains("// v2SplitSum") && !$0.contains("for(int i=0;i<64;++i)") }),
                      cloth.allSatisfy({ $0.contains("// v2AnalyticShadow") }) else {
                    throw NSError(domain: "DailyCombinedClothAudit", code: 1,
                                  userInfo: [NSLocalizedDescriptionKey: "Production RS shaders were not installed"])
                }
                try writeDailyPerf(["profile": "RS", "ballPrograms": balls, "clothPrograms": cloth], outputName + "-programs-before")
            }
            var changed = candidateEnabled ? try requireClothPrototype(s) : 0
            if shaderCandidates && name.hasPrefix("ab-shader-new-") {
                try applyCachedBlockerGeometry(to: s)
                try applyCachedReflectionSamples(to: s)
            }
            if name.hasPrefix("ab-audit-cached-geometry") { try applyCachedBlockerGeometry(to: s) }
            if name == "ab-audit-reflection-off" {
                for node in s.allBallNodes.values {
                    node.enumerateHierarchy { part, _ in
                        for m in part.geometry?.materials ?? [] {
                            guard let source = m.shaderModifiers?[.surface], source.contains("for(int i=0;i<64;++i)") else { continue }
                            m.shaderModifiers?[.surface] = source.replacingOccurrences(of: "for(int i=0;i<64;++i)", with: "for(int i=0;i<0;++i)")
                            changed += 1
                        }
                    }
                }
                XCTAssertGreaterThan(changed, 0)
            }
            if name == "ab-audit-cloth-shader-off" {
                s.tableNode?.enumerateHierarchy { node, _ in
                    for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                        m.shaderModifiers = nil; m.lightingModel = .constant; changed += 1
                    }
                }
                XCTAssertGreaterThan(changed, 0)
            }
            if name == "ab-audit-cloth-pbr-off" || name == "ab-audit-contact-off" {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                        if name == "ab-audit-cloth-pbr-off" { m.lightingModel = .constant; changed += 1 }
                        else if let source = m.shaderModifiers?[.surface] {
                            let next = source.replacingOccurrences(of: #"contactVisibility \*= [^;]+;"#, with: "contactVisibility *= 1.0;", options: .regularExpression)
                            XCTAssertNotEqual(next, source); m.shaderModifiers?[.surface] = next; changed += 1
                        }
                    }
                }
                XCTAssertGreaterThan(changed, 0)
            }
            if name == "ab-audit-native-shadow-off" {
                s.rootNode.enumerateHierarchy { node, _ in
                    if node.light?.castsShadow == true { node.light?.castsShadow = false; changed += 1 }
                }
                XCTAssertGreaterThan(changed, 0)
            }
            if name == "ab-shadow-8x2" || name == "ab-shadow-4x2" {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for m in node.geometry?.materials ?? [] where m.name == "TaiNi" {
                        guard let source = m.shaderModifiers?[.surface] else { continue }
                        var program = source.replacingOccurrences(of: "int samplesZ=shadowPossible?4:2;", with: "int samplesZ=2;")
                        if name == "ab-shadow-4x2" {
                            program = program.replacingOccurrences(of: "int samplesX=shadowPossible?8:2;", with: "int samplesX=shadowPossible?4:2;")
                        }
                        XCTAssertNotEqual(source, program)
                        m.shaderModifiers?[.surface] = program
                        changed += 1
                    }
                }
                XCTAssertGreaterThan(changed, 0)
            }
            if name == "ab-audit-direct-shadow-off" || name == "ab-no-direct-shadow" || name == "ab-3d-no-direct-shadow" || name == "ab-cloth-native" {
                s.tableNode?.enumerateChildNodes { node, _ in
                    for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                        if name == "ab-cloth-native" { material.shaderModifiers = nil; changed += 1 }
                        else if let source = material.shaderModifiers?[.surface], source.contains("if(shadowPossible)") {
                            // Keep lighting sample count; isolate only ball occlusion loop.
                            material.shaderModifiers?[.surface] = source.replacingOccurrences(of: "if(shadowPossible)", with: "if(false)")
                            changed += 1
                        }
                    }
                }
                XCTAssertGreaterThan(changed, 0)
            }
            if name == "ab-audit-ball-native" || name == "ab-ball-native" || name == "ab-3d-ball-native" {
                for node in s.allBallNodes.values {
                    node.enumerateHierarchy { part, _ in
                        for material in part.geometry?.materials ?? [] { material.shaderModifiers = nil; changed += 1 }
                    }
                }
                XCTAssertGreaterThan(changed, 0)
            }
            if combinedClothAudit {
                var clothPrograms = [String](), clothModels = [String]()
                var seen = Set<ObjectIdentifier>()
                s.tableNode?.enumerateHierarchy { node, _ in
                    for m in node.geometry?.materials ?? [] where m.name == "TaiNi" && seen.insert(ObjectIdentifier(m)).inserted {
                        let program = m.shaderModifiers?[.surface] ?? ""
                        clothPrograms.append(program); clothModels.append(m.lightingModel.rawValue)
                        if name == "ab-audit-cloth-shader-off" {
                            XCTAssertTrue(program.isEmpty); XCTAssertEqual(m.lightingModel, .constant)
                        } else {
                            XCTAssertTrue(program.contains("// v2AnalyticShadow"))
                            XCTAssertEqual(m.lightingModel, (name == "ab-audit-cloth-pbr-off" || candidateEnabled) ? .constant : .physicallyBased)
                        }
                    }
                }
                XCTAssertFalse(clothModels.isEmpty)
                XCTAssertEqual(changed, name.hasPrefix("ab-audit-base-") ? 0 : clothModels.count)
                try writeDailyPerf(["clothPrograms": clothPrograms, "clothModels": clothModels], outputName + "-programs-after")
            }
            let mode: AngleTrainingScene.CameraMode = is3D ? .perspective3D : .topDown2DRotated
            s.setCameraMode(mode, animated: false)
            XCTAssertEqual(s.currentCameraMode, mode)
            XCTAssertEqual(s.cameraNode.camera?.usesOrthographicProjection, !is3D)
            if !room { s.rootNode.childNode(withName: "reference_room", recursively: false)?.isHidden = true }
            s.cameraRig?.fitRotatedTable(viewSize: window.bounds.size)
            if !is3D { s.cameraRig?.applyTopDown2DRotated() }
            let view = MTKView(frame: window.bounds, device: device)
            view.colorPixelFormat = .bgra8Unorm_srgb
            view.depthStencilPixelFormat = .depth32Float_stencil8
            view.sampleCount = aa; view.framebufferOnly = false
            view.preferredFramesPerSecond = fps
            view.autoResizeDrawable = false
            view.drawableSize = CGSize(width: window.bounds.width * window.screen.scale * scale,
                                       height: window.bounds.height * window.screen.scale * scale)
            let probe = ReferenceFrameProbe(scene: s, device: device)
            if let localField, !name.hasSuffix("-C") { probe.beforeRender = { localField.encode(into: $0) } }
            probe.movesCamera = is3D && !samplingComparison && !loopComparison && !packingComparison && !costIsolation3D && !completeAudit && !shaderCandidates && balancedMode == 0 && specializedMode == 0
            if let legacyContact {
                probe.retainedContact = legacyContact
                probe.renderer.delegate = legacyContact
            }
            view.delegate = probe
            window.addSubview(view)
            // Require actual foreground draws before warming the measured window.
            // A newly launched device host may not have an active drawable yet.
            if rankingMode > 0 || specializedMode > 0 {
                let readyDeadline = CACurrentMediaTime() + 15
                while (UIApplication.shared.applicationState != .active || probe.frame < 15) && CACurrentMediaTime() < readyDeadline {
                    try await Task.sleep(for: .milliseconds(100))
                }
                guard UIApplication.shared.applicationState == .active, probe.frame >= 15 else {
                    view.isPaused = true; view.delegate = nil; view.removeFromSuperview(); probe.renderer.scene = nil
                    try writeDailyPerf(["stoppedBefore": name, "reason": "Foreground drawable unavailable", "frames": probe.frame, "applicationState": UIApplication.shared.applicationState.rawValue], "ab-stopped")
                    throw NSError(domain: "DailyCostRanking", code: 1, userInfo: [NSLocalizedDescriptionKey: "No active drawing baseline; stop instead of continuing invalid comparisons"])
                }
            }
            // Warm shader/pipeline caches outside measured samples.
            try await Task.sleep(for: .seconds(2))
            let firstFrame = probe.frame
            let start = CACurrentMediaTime()
            let startAllocated = device.currentAllocatedSize
            let memoryStart = dailyMemory()
            try await Task.sleep(for: .seconds(duration))
            view.isPaused = true
            let end = CACurrentMediaTime()
            try await Task.sleep(for: .milliseconds(500))
            let rows = probe.samples.snapshot().filter { ($0["frame"] ?? -1) >= Double(firstFrame) }
            let report: [String: Any] = ["name": name, "gpuDevice": device.name,
                "requestedFPS": fps, "screenMaximumFPS": window.screen.maximumFramesPerSecond,
                "width": view.drawableSize.width, "height": view.drawableSize.height,
                "sampleCount": aa, "room": room, "cameraMoves": probe.movesCamera,
                "warmPair": warmPair, "thermalStart": thermalStart, "thermal": ProcessInfo.processInfo.thermalState.rawValue, "duration": end-start, "frames": rows, "allocatedStart": startAllocated,
                "allocatedEnd": device.currentAllocatedSize, "memoryStart": memoryStart, "memoryEnd": dailyMemory(),
                "executionEnvironment": executionEnvironment, "rankingMode": rankingMode, "combinedClothAudit": combinedClothAudit, "clothCandidateComparison": clothCandidateComparison, "clothPrototype": candidateEnabled, "sceneProfile": s.renderingProfile.rawValue, "reflectionBreakdown": reflectionBreakdown, "localShadowPrototype": localShadowPrototype, "costAttribution": costAttribution,
                "note": "MTKView with production scene and fixed real break board. GPU command-buffer time is for the executing device; draw intervals are not presented frames. Forced continuous rendering, no full SwiftUI page or prediction loop."]
            try writeDailyPerf(report, outputName)
            XCTAssertGreaterThan(rows.count, 10)
            XCTAssertEqual(rows.filter { ($0["error"] ?? 0) > 0 }.count, 0)
            if (rankingMode > 0 || specializedMode > 0) && (rows.count <= 10 || rows.contains(where: { ($0["error"] ?? 0) > 0 })) {
                view.delegate = nil; view.removeFromSuperview(); probe.renderer.scene = nil
                throw NSError(domain: "DailyCostRanking", code: 2, userInfo: [NSLocalizedDescriptionKey: "Invalid GPU sample window; abort batch"])
            }
            if specializedMode > 0 {
                var ballPrograms = [String](), clothPrograms = [String]()
                var seen = Set<ObjectIdentifier>()
                s.rootNode.enumerateHierarchy { node, _ in
                    for material in node.geometry?.materials ?? [] where seen.insert(ObjectIdentifier(material)).inserted {
                        guard let source = material.shaderModifiers?[.surface] else { continue }
                        if source.contains("roomReflection") { ballPrograms.append(source) }
                        if material.name == "TaiNi" { clothPrograms.append(source) }
                    }
                }
                let profile = String(name.split(separator: "-").last!)
                XCTAssertFalse(ballPrograms.isEmpty)
                XCTAssertFalse(clothPrograms.isEmpty)
                XCTAssertTrue(ballPrograms.allSatisfy { $0.contains("for(int i=0;i<64;++i)") == (["A", "S", "L", "C", "G"].contains(profile)) })
                XCTAssertTrue(clothPrograms.allSatisfy { $0.contains("// v2AnalyticShadow") == (["S", "RS", "L", "C"].contains(profile)) })
                try writeDailyPerf(["profile": profile, "ballPrograms": ballPrograms, "clothPrograms": clothPrograms], name + "-programs")
                probe.captureNextFrameURL = dailyPerfDirectory.appendingPathComponent(outputName + "-drawable.png")
                view.isPaused = false
                try await Task.sleep(for: .milliseconds(200))
                view.isPaused = true
                XCTAssertTrue(probe.capturedFrame, "Actual measured-path drawable must be readable")
                if costAttribution && name.hasSuffix("-0-A") {
                    var originals: [(SCNGeometry, [SCNMaterial])] = []
                    var visited = Set<ObjectIdentifier>()
                    let ballGeometries = Set(s.allBallNodes.values.flatMap { ball -> [ObjectIdentifier] in
                        var ids = [ObjectIdentifier]()
                        ball.enumerateHierarchy { node, _ in if let geometry = node.geometry { ids.append(ObjectIdentifier(geometry)) } }
                        return ids
                    })
                    var inventory: [[String: Any]] = []
                    s.rootNode.enumerateHierarchy { node, _ in
                        guard let geometry = node.geometry, visited.insert(ObjectIdentifier(geometry)).inserted else { return }
                        originals.append((geometry, geometry.materials))
                        inventory.append(["node": node.name ?? "", "materials": geometry.materials.map { $0.name ?? "" }, "vertices": geometry.sources(for: .vertex).first?.vectorCount ?? 0, "elements": geometry.elements.count, "primitives": geometry.elements.reduce(0) { $0 + $1.primitiveCount }, "hidden": node.isHidden])
                        geometry.materials = geometry.materials.map { old in
                            let m = SCNMaterial()
                            m.lightingModel = .constant
                            let color: UIColor = ballGeometries.contains(ObjectIdentifier(geometry)) ? .red : old.name == "TaiNi" ? .green : .black
                            m.diffuse.contents = color
                            m.isDoubleSided = old.isDoubleSided
                            return m
                        }
                    }
                    let oldBackground = s.background.contents
                    s.background.contents = UIColor.black
                    probe.capturedFrame = false
                    probe.captureNextFrameURL = dailyPerfDirectory.appendingPathComponent(outputName + "-coverage.png")
                    view.isPaused = false
                    try await Task.sleep(for: .milliseconds(250))
                    view.isPaused = true
                    XCTAssertTrue(probe.capturedFrame)
                    for (geometry, materials) in originals { geometry.materials = materials }
                    s.background.contents = oldBackground
                    try writeDailyPerf(inventory, name + "-inventory")
                }
            }
            if rankingMode > 0 {
                probe.captureNextFrameURL = dailyPerfDirectory.appendingPathComponent(outputName + "-drawable.png")
                view.isPaused = false
                try await Task.sleep(for: .milliseconds(200))
                view.isPaused = true
                XCTAssertTrue(probe.capturedFrame, "Ranking requires actual drawable evidence")
                try writeDailyPerf(["visibleBallKeys": s.visibleBalls().keys.sorted(), "changedMaterialsOrLights": changed, "profile": combinedClothAudit ? "RS" : "A reference"], outputName + "-fixture")
            }
            do {
                let image = probe.renderer.snapshot(atTime: CACurrentMediaTime(), with: CGSize(width: 588,height: 1000), antialiasingMode: .multisampling4X)
                try XCTUnwrap(image.pngData()).write(to: dailyPerfDirectory.appendingPathComponent(outputName + ".png"))
            }
            view.delegate = nil; view.removeFromSuperview(); probe.renderer.scene = nil
            try await Task.sleep(for: .milliseconds(300))
            #if !targetEnvironment(simulator)
            if completeAudit || balancedMode > 0 || specializedMode > 0 {
                // All render views have stopped. Cool between items; each new item
                // must start nominal. Surface temperature remains user-reported.
                var coolingRows: [[String: Any]] = []
                for attempt in 0..<24 {
                    try await Task.sleep(for: .seconds(5))
                    let state = ProcessInfo.processInfo.thermalState.rawValue
                    coolingRows.append(["attempt": attempt, "thermal": state, "unix": Date().timeIntervalSince1970])
                    if attempt >= 2 && state == 0 { break }
                }
                try writeDailyPerf(coolingRows, name + "-cooling")
                guard ProcessInfo.processInfo.thermalState == .nominal else {
                    try writeDailyPerf(["stoppedAfter": name, "reason": "Cooling did not reach nominal"], "ab-stopped")
                    XCTFail("Complete audit stopped at cooling limit; preserve partial rows")
                    return
                }
            }
            #endif
        }
    }

    func testDailySceneIdleAndLifecycle() async throws {
        try await checkDailySceneIdleAndLifecycle(specialized: false)
    }

    func testSpecializedSceneIdleAndLifecycle() async throws {
        try await checkDailySceneIdleAndLifecycle(specialized: true)
    }

    private func checkDailySceneIdleAndLifecycle(specialized: Bool) async throws {
        try dailyPerfGate()
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let window = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow))
        let oldFPS = UserPreferences.shared.renderFrameRate
        UserPreferences.shared.renderFrameRate = .fps60
        defer { UserPreferences.shared.renderFrameRate = oldFPS }
        var weakScenes: [DailyWeakScene] = []
        var rows: [[String: Any]] = []
        for cycle in 0..<10 {
            try autoreleasepool {
                let s = try scene(mobile: true)
                let runner = BreakFlowRunner(scene: s, game: .chineseEightBall, seed: 52)
                runner.rackUp()
                if specialized { try applySpecializedReflection(to: s); try applySpecializedShadow(to: s) }
                weakScenes.append(DailyWeakScene(s))
                let view = SCNView(frame: window.bounds)
                view.scene = s; view.pointOfView = s.cameraNode
                view.antialiasingMode = .multisampling4X
                view.delegate = s.contactOcclusion
                let count = ReferenceLockedFrameCount()
                s.contactOcclusion?.didRenderFrame = { count.increment() }
                let coordinator = AngleSceneView.Coordinator(scene: s, cameraMode: .perspective3D, interactionMode: .cameraControl)
                coordinator.scnView = view; coordinator.contentIsAnimating = false
                window.addSubview(view); coordinator.startRenderLoop(); coordinator.requestInteractiveFrames()
                // Let caller inspect the presented scene asynchronously, then dismantle the production coordinator.
                dailyLifecyclePending = (s, view, coordinator, count, runner)
            }
            try await Task.sleep(for: .seconds(2))
            let before = dailyLifecyclePending!.3.value
            try await Task.sleep(for: .seconds(3))
            let idleFrames = dailyLifecyclePending!.3.value-before
            rows.append(["cycle": cycle, "idleFrames3s": idleFrames,
                         "isPlaying": dailyLifecyclePending!.1.isPlaying,
                         "allocatedDuring": device.currentAllocatedSize])
            AngleSceneView.dismantleUIView(dailyLifecyclePending!.1, coordinator: dailyLifecyclePending!.2)
            dailyLifecyclePending!.1.delegate = nil
            dailyLifecyclePending!.1.removeFromSuperview()
            dailyLifecyclePending!.0.contactOcclusion?.didRenderFrame = nil
            dailyLifecyclePending = nil
            try await Task.sleep(for: .seconds(1))
            rows[rows.count-1]["liveScenesAfterExit"] = weakScenes.filter { $0.value != nil }.count
            rows[rows.count-1]["allocatedAfter"] = device.currentAllocatedSize
            rows[rows.count-1]["memoryAfter"] = dailyMemory()
            try writeDailyPerf(rows, specialized ? "specialized-lifecycle" : "lifecycle")
            XCTAssertEqual(weakScenes.filter { $0.value != nil }.count, 0, "Exited scenes must release")
            XCTAssertLessThanOrEqual(idleFrames, 5, "Stable shared SCNView must not continuously redraw")
        }
    }

    /// Normal shots only: production VM + SceneKit actions + production pacing.
    /// Isolated scene host; full FreePlay SwiftUI chrome is measured separately.
    func testDailyNormalShotPhases() async throws {
        try await measureDailyNormalShotPhases(fps: .fps60)
    }

    func testDailyNormal3DShotPhases() async throws {
        try await measureDailyNormalShotPhases(fps: .fps60, mode: .perspective3D, trials: 2)
    }

    func testDailyNormalShotPhases30FPS() async throws {
        try await measureDailyNormalShotPhases(fps: .fps30)
    }

    private func measureDailyNormalShotPhases(fps: RenderFrameRate, mode: AngleTrainingScene.CameraMode = .topDown2DRotated, trials: Int = 4, specialized: Bool = false, includesAim: Bool = false, clothPrototype: Bool = false) async throws {
        try dailyPerfGate()
        #if !targetEnvironment(simulator)
        try FileManager.default.removeItem(at: dailyPerfDirectory.deletingLastPathComponent().appendingPathComponent("run-daily-render-diagnostics"))
        try XCTSkipUnless(ProcessInfo.processInfo.thermalState == .nominal, "Normal-shot audit requires nominal start")
        #endif
        let window = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow))
        let oldFPS = UserPreferences.shared.renderFrameRate
        UserPreferences.shared.renderFrameRate = fps
        defer { UserPreferences.shared.renderFrameRate = oldFPS }
        let board = BreakSimulator.breakShot(rack: RackLayout.make(.chineseEightBall, seed: 52), power: 8)
        XCTAssertTrue(board.settled)
        let vm = PositionPlayViewModel()
        vm.scene.usesClothLightingPrototype = clothPrototype
        if clothPrototype { vm.scene.renderingProfile = .combined }
        vm.setupScene(mobileRendering: true)
        if clothPrototype { try requireClothPrototype(vm.scene) }
        if specialized && !clothPrototype {try applySpecializedReflection(to: vm.scene);try applySpecializedShadow(to: vm.scene)}
        vm.cameraMode = mode
        vm.scene.setCameraMode(mode, animated: false)
        let view = SCNView(frame: window.bounds)
        view.scene = vm.scene; view.pointOfView = vm.scene.cameraNode
        view.antialiasingMode = .multisampling4X
        let frames = ReferenceLockedFrameCount()
        vm.scene.contactOcclusion?.didRenderFrame = { frames.increment() }
        let coordinator = AngleSceneView.Coordinator(scene: vm.scene, cameraMode: mode, interactionMode: .cameraControl)
        coordinator.scnView = view; coordinator.contentIsAnimating = false
        window.addSubview(view); coordinator.startRenderLoop(); coordinator.requestInteractiveFrames()
        defer {
            AngleSceneView.dismantleUIView(view, coordinator: coordinator)
            view.removeFromSuperview(); vm.scene.contactOcclusion?.didRenderFrame = nil
        }
        func cpuSeconds() -> Double {
            var usage = rusage()
            XCTAssertEqual(getrusage(RUSAGE_SELF, &usage), 0)
            return Double(usage.ru_utime.tv_sec + usage.ru_stime.tv_sec)
                + Double(usage.ru_utime.tv_usec + usage.ru_stime.tv_usec) / 1_000_000
        }
        var rows: [[String: Any]] = []
        func begin(_ phase: String, _ trial: Int) throws -> (Double, Double, Int, Double) {
            try writeDailyPerf(["phase": phase, "trial": trial, "pid": getpid(), "unix": Date().timeIntervalSince1970], "normal-shot-current")
            return (CACurrentMediaTime(), cpuSeconds(), frames.value, vm.entryTiming["completedSolves", default: 0])
        }
        func end(_ phase: String, _ trial: Int, _ start: (Double, Double, Int, Double)) throws {
            let wall = CACurrentMediaTime() - start.0
            rows.append(["phase": phase, "trial": trial, "wallSeconds": wall,
                         "cpuSeconds": cpuSeconds() - start.1, "frames": frames.value - start.2,
                         "completedSolves": vm.entryTiming["completedSolves", default: 0] - start.3,
                         "timing": vm.entryTiming, "memory": dailyMemory(),
                         "isPlaying": view.isPlaying, "ballCount": vm.onTableKeys.count,
                         "mode": mode == .perspective3D ? "3D" : "2D", "thermal": ProcessInfo.processInfo.thermalState.rawValue])
            try writeDailyPerf(rows, mode == .perspective3D ? "normal-3d-shot-phases" : "normal-shot-phases")
        }
        for trial in 0..<trials {
            guard ProcessInfo.processInfo.thermalState.rawValue < 2 else {
                XCTFail("Stop normal-shot diagnostic at severe thermal state"); return
            }
            vm.aimMode = .free
            vm.loadBoard(board.board)
            vm.velocity = trial % 2 == 0 ? 1.5 : 3.6
            let target = try XCTUnwrap(board.board.onTable.keys.sorted().first { $0 != PositionPlayBall.cueKey })
            vm.handleTableTap(world: try XCTUnwrap(vm.scene.allBallNodes[target]).position)
            let readyDeadline = CACurrentMediaTime() + 10
            while vm.isComputing && CACurrentMediaTime() < readyDeadline { try await Task.sleep(for: .milliseconds(20)) }
            XCTAssertFalse(vm.isComputing)
            XCTAssertTrue(vm.bankAlternatives.isEmpty)
            XCTAssertTrue(try XCTUnwrap(vm.solvedShot).shot.isFree)
            try await Task.sleep(for: .seconds(2))
            let idle = try begin("idle-before", trial)
            try await Task.sleep(for: .seconds(3))
            try end("idle-before", trial, idle)
            if includesAim {
                let aim = try begin("continuous-aim", trial)
                vm.setAimWheelDragging(true)
                for update in 0..<180 {
                    vm.nudgeFreeAim(byDegrees: update < 90 ? 0.04 : -0.04)
                    coordinator.requestInteractiveFrames()
                    try await Task.sleep(for: .milliseconds(16))
                }
                vm.setAimWheelDragging(false)
                try end("continuous-aim", trial, aim)
                let settle = try begin("aim-settle", trial)
                try await Task.sleep(for: .milliseconds(600))
                let settleDeadline = CACurrentMediaTime() + 10
                while vm.isComputing && CACurrentMediaTime() < settleDeadline { try await Task.sleep(for: .milliseconds(5)) }
                XCTAssertFalse(vm.isComputing)
                try end("aim-settle", trial, settle)
            }
            let solve = try begin("normal-predict", trial)
            vm.recompute()
            let deadline = CACurrentMediaTime() + 10
            while vm.isComputing && CACurrentMediaTime() < deadline { try await Task.sleep(for: .milliseconds(5)) }
            XCTAssertFalse(vm.isComputing)
            XCTAssertTrue(vm.bankAlternatives.isEmpty)
            try end("normal-predict", trial, solve)
            let play = try begin("playback", trial)
            let prediction = try XCTUnwrap(vm.solvedShot).prediction
            print("NORMAL_SHOT trial=\(trial) duration=\(prediction.duration) cpuDirectMS=\(vm.entryTiming["directMs", default: -1]) pid=\(getpid())")
            vm.play()
            XCTAssertTrue(vm.isPlaying)
            coordinator.contentIsAnimating = vm.isPlaying
            coordinator.requestInteractiveFrames()
            let playDeadline = CACurrentMediaTime() + 45
            while vm.isPlaying && CACurrentMediaTime() < playDeadline {
                try await Task.sleep(for: .milliseconds(50))
                coordinator.contentIsAnimating = vm.isPlaying
            }
            XCTAssertFalse(vm.isPlaying)
            try end("playback", trial, play)
            try await Task.sleep(for: .seconds(2))
            let after = try begin("idle-after", trial)
            try await Task.sleep(for: .seconds(3))
            try end("idle-after", trial, after)
        }
        try writeDailyPerf(["phase": "finished", "pid": getpid()], "normal-shot-current")
    }

    func testDailyNormalPredictionOnly() async throws {
        try dailyPerfGate()
        var rows: [[String: Any]] = []
        for seed in 52...54 {
            let result = BreakSimulator.breakShot(rack: RackLayout.make(.chineseEightBall, seed: UInt64(seed)), power: 8)
            XCTAssertTrue(result.settled)
            let target = try XCTUnwrap(result.board.onTable.keys.sorted().first { $0 != PositionPlayBall.cueKey })
            for velocity in [1.5, 3.6] {
                for pocket in 0..<6 {
                    let shot = PlannedShot(targetKey: target, pocket: try XCTUnwrap(ShotIntent.pocketId(for: pocket)), velocity: velocity, spinX: 0, spinY: 0)
                    let start = CACurrentMediaTime()
                    let prediction = try XCTUnwrap(PositionPlayShotSolver.solve(before: result.board, shot: shot, surfaceY: result.surfaceY))
                    rows.append(["seed": seed, "pocket": pocket, "velocity": velocity,
                                 "ms": (CACurrentMediaTime() - start) * 1000,
                                 "feasible": prediction.feasible, "settled": prediction.hasFinalTableState,
                                 "duration": prediction.duration, "potted": prediction.simObjectPotted])
                }
            }
            try await Task.sleep(for: .milliseconds(10))
        }
        try writeDailyPerf(rows, "normal-direct-physics")
    }

    func testDailyFixedPhysicsCosts() async throws {
        try dailyPerfGate()
        var rows: [[String: Any]] = []
        for seed in 52...54 {
            let start = CACurrentMediaTime()
            let rack = RackLayout.make(.chineseEightBall, seed: UInt64(seed))
            let result = BreakSimulator.breakShot(rack: rack, power: 8)
            rows.append(["kind": "break", "seed": seed, "ms": (CACurrentMediaTime()-start)*1000, "settled": result.settled])
            XCTAssertTrue(result.settled)
            guard let cuePoint = result.board.onTable[PositionPlayBall.cueKey],
                  let targetKey = result.board.onTable.keys.sorted().first(where: { $0 != PositionPlayBall.cueKey }),
                  let targetPoint = result.board.onTable[targetKey] else { XCTFail("Missing fixed shot input"); return }
            let cue = PositionPlayShotSolver.scenePoint(cuePoint, surfaceY: result.surfaceY)
            let target = PositionPlayShotSolver.scenePoint(targetPoint, surfaceY: result.surfaceY)
            for pocket in 0..<6 {
                let shot = PlannedShot(targetKey: targetKey, pocket: try XCTUnwrap(ShotIntent.pocketId(for: pocket)), velocity: 1.5, spinX: 0, spinY: 0)
                let t0 = CACurrentMediaTime()
                let direct = try XCTUnwrap(PositionPlayShotSolver.solve(before: result.board, shot: shot, surfaceY: result.surfaceY))
                let directMs = (CACurrentMediaTime()-t0)*1000
                let bankStart = CACurrentMediaTime()
                var banks = 0
                if !direct.feasible {
                    banks = DirectPotBankFallback.solveBankAlternatives(cue: cue, object: target, pocketIndex: pocket,
                        surfaceY: result.surfaceY, power: 1.5,
                        obstacles: DirectPotBankFallback.obstacles(before: result.board, targetKey: targetKey, surfaceY: result.surfaceY)).count
                }
                rows.append(["kind": "predict", "seed": seed, "target": targetKey, "pocket": pocket,
                             "directMs": directMs, "bankMs": (CACurrentMediaTime()-bankStart)*1000,
                             "bankAttempted": !direct.feasible, "bankCount": banks])
                try writeDailyPerf(rows, "physics")
                try await Task.sleep(for: .milliseconds(10))
            }
        }
    }
}

@MainActor private var dailyLifecyclePending: (AngleTrainingScene, SCNView, AngleSceneView.Coordinator, ReferenceLockedFrameCount, BreakFlowRunner)?
private final class DailyWeakScene {
    weak var value: AngleTrainingScene?
    init(_ value: AngleTrainingScene) { self.value = value }
}

private final class ContactWriteCountingMaterial: SCNMaterial {
    var writes = 0
    override func setValue(_ value: Any?, forKey key: String) {
        if key == "contactUniforms" || key.hasPrefix("contactGroup") { writes += 1 }
        super.setValue(value, forKey: key)
    }
}

extension RenderQualityV62Tests {
    private func applySpecializedReflection(to scene: AngleTrainingScene) throws {
        let probe = try XCTUnwrap(scene.roomReflectionProbe)
        _ = try XCTUnwrap(probe.prefiltered())
        var count = 0
        for node in scene.allBallNodes.values {
            node.enumerateHierarchy { child, _ in
                for material in child.geometry?.materials ?? [] {
                    guard let source = material.shaderModifiers?[.surface], source.contains("roomReflection") else { continue }
                    let candidate = MobileReferenceLighting.filteredBallShader(source)
                    XCTAssertTrue(candidate.contains("// v2SplitSum"))
                    XCTAssertFalse(candidate.contains("for(int i=0;i<64;++i)"))
                    XCTAssertEqual(MobileReferenceLighting.referenceBallShader(candidate), source)
                    material.shaderModifiers?[.surface] = candidate
                    probe.install(on: material)
                    count += 1
                }
            }
        }
        XCTAssertGreaterThan(count, 0)
    }

    private func applySpecializedShadow(to scene: AngleTrainingScene) throws {
        let old = MobileReferenceLighting.directShadowShader(ballCount: scene.allBallNodes.count, specialized: false)
        let candidate = MobileReferenceLighting.analyticDirectShadowShader(ballCount: scene.allBallNodes.count)
        XCTAssertFalse(candidate.contains("int samplesX=shadowPossible?"))
        XCTAssertTrue(candidate.contains("// v2AnalyticShadow"))
        var unique=Set<ObjectIdentifier>(),count=0
        scene.tableNode?.enumerateHierarchy { node, _ in
            for material in node.geometry?.materials ?? [] where material.name == "TaiNi" && unique.insert(ObjectIdentifier(material)).inserted {
                guard let source=material.shaderModifiers?[.surface] else { continue }
                XCTAssertTrue(source.contains(old))
                material.shaderModifiers?[.surface]=source.replacingOccurrences(of:old,with:candidate)
                    .replacingOccurrences(of:"#pragma body",with:MobileReferenceLighting.analyticShadowFunctions+"\n#pragma body")
                count += 1
            }
        }
        XCTAssertGreaterThan(count,0)
    }

    func testSpecializedMovingShadowSameFrame() throws {
        try compareCanopyMovingFrames(specialized: true)
    }

    func testSpecializedShadowVisuals() throws {
        try dailyPerfGate()
        let root=dailyPerfDirectory.appendingPathComponent("specialized-shadow")
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        for fixture in ["sparse","cluster","rail","air"] {
            for pose in ["2d","closeup"] {
                for variant in ["A","S","RS"] {
                    let s=try scene(mobile:true)
                    let radius=AngleSceneCalculator.ballRadius
                    for (index,key) in (["cue"]+(1...15).map{"_\($0)"}).enumerated() {
                        guard let node=(key == "cue" ? s.cueBallNode : s.allBallNodes[key]) else { continue }
                        node.isHidden=false;node.opacity=1
                        let step:Float=fixture == "cluster" ? radius*2.05 : 0.12
                        node.position=SCNVector3(-0.45+Float(index%4)*step,s.surfaceY+radius, -0.18+Float(index/4)*step)
                        if fixture == "sparse" && index>2 {node.isHidden=true}
                        if fixture == "rail" {node.position.z = -0.605+Float(index/4)*0.12}
                        if fixture == "air" && index<3 {node.position.y += Float(index+1)*0.08}
                    }
                    if pose == "2d" {s.setCameraMode(.topDown2DRotated,animated:false);s.cameraRig?.applyTopDown2DRotated()}
                    else {s.setCameraMode(.perspective3D,animated:false);s.cameraNode.position=SCNVector3(-0.65,s.surfaceY+0.4,0.8);s.cameraNode.look(at:SCNVector3(-0.25,s.surfaceY+radius,-0.15))}
                    if variant != "A" {try applySpecializedShadow(to:s)}
                    if variant == "RS" {try applySpecializedReflection(to:s)}
                    let renderer=SCNRenderer(device:try XCTUnwrap(MTLCreateSystemDefaultDevice()),options:nil)
                    renderer.scene=s;renderer.pointOfView=s.cameraNode;renderer.delegate=s.contactOcclusion
                    for frame in 0..<6 {
                        s.cueBallNode?.position.x -= 0.006
                        SCNTransaction.flush()
                        let image=renderer.snapshot(atTime:Double(frame)/60,with:CGSize(width:600,height:1000),antialiasingMode:.multisampling4X)
                        try XCTUnwrap(image.pngData()).write(to:root.appendingPathComponent("\(fixture)-\(pose)-\(variant)-\(frame).png"))
                    }
                }
            }
        }
    }

    func testSpecializedAppearanceAndPocketBoundaries() throws {
        try dailyPerfGate()
        let root=dailyPerfDirectory.appendingPathComponent("specialized-boundaries")
        try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
        for variant in ["A","RS"] {
            let s=try scene(mobile:true)
            if variant == "RS" {try applySpecializedReflection(to:s);try applySpecializedShadow(to:s)}
            let renderer=SCNRenderer(device:try XCTUnwrap(MTLCreateSystemDefaultDevice()),options:nil)
            renderer.scene=s;renderer.pointOfView=s.cameraNode;renderer.delegate=s.contactOcclusion
            for index in 0..<max(BallStickerStyle.allCases.count,ClothColor.allCases.count) {
                _=s.applyClothColor(ClothColor.allCases[index % ClothColor.allCases.count])
                _=s.applyTableStyle(TableStyle.allCases[index % TableStyle.allCases.count])
                s.applyBallStickerStyle(BallStickerStyle.allCases[index % BallStickerStyle.allCases.count])
                s.installReferenceRoom(style:RoomStyle.allCases[index % RoomStyle.allCases.count])
                if variant == "RS" {
                    for node in s.allBallNodes.values { node.enumerateHierarchy { part,_ in
                        for material in part.geometry?.materials ?? [] where material.shaderModifiers?[.surface]?.contains("roomReflection") == true {
                            XCTAssertTrue(material.shaderModifiers?[.surface]?.contains("// v2SplitSum") == true)
                            XCTAssertTrue((material.value(forKey:"filteredRoom") as? SCNMaterialProperty) === s.roomReflectionProbe?.prefiltered()?.environmentProperty)
                        }
                    } }
                }
                s.cameraNode.position=SCNVector3(-0.45,s.surfaceY+0.3,0.65)
                s.cameraNode.look(at:SCNVector3(-0.2,s.surfaceY+0.028575,0))
                SCNTransaction.flush()
                let shot=renderer.snapshot(atTime:0,with:CGSize(width:600,height:1000),antialiasingMode:.multisampling4X)
                try XCTUnwrap(shot.pngData()).write(to:root.appendingPathComponent("styles-\(variant)-\(index).png"))
            }
            let pockets=AngleSceneCalculator.pocketPositions(surfaceY:s.surfaceY)
            s.hideAllBalls()
            for (index,pocket) in pockets.enumerated() {
                let ball=try XCTUnwrap(s.cueBallNode)
                ball.isHidden=false;ball.opacity=1
                ball.position=SCNVector3(pocket.x,s.surfaceY-0.10,pocket.z)
                s.cameraNode.position=SCNVector3(pocket.x+(pocket.x<0 ? -0.18:0.18),s.surfaceY-0.06,pocket.z+(pocket.z<0 ? -0.42:0.42))
                s.cameraNode.look(at:ball.position)
                SCNTransaction.flush()
                let shot=renderer.snapshot(atTime:0,with:CGSize(width:600,height:600),antialiasingMode:.multisampling4X)
                try XCTUnwrap(shot.pngData()).write(to:root.appendingPathComponent("below-pocket-\(variant)-\(index).png"))
            }
        }
    }

    func testOfflineExportKeepsReferenceAppearance() throws {
        try dailyPerfGate()
        XCTAssertEqual(MobileReferenceLighting.specializedProfile.rawValue, "A")
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let directory = root.appendingPathComponent("content/position_play/sequences")
        let source = try XCTUnwrap(FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil).first { $0.lastPathComponent.hasPrefix("drill_c001__") && $0.pathExtension == "json" })
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        let sequence = try decoder.decode(PositionPlaySequence.self, from: Data(contentsOf: source))
        for mobile in [false, true] {
            var options = SequenceVideoExporter.Options.teaching()
            options.size = CGSize(width: 360, height: 640)
            options.useAppAppearance = mobile
            options.renderRecipe = mobile ? .legacyMobile : nil
            let frames = SequenceVideoExporter.renderStills(sequence: sequence, options: options)
            let shot = try XCTUnwrap(frames.first { $0.name == "s01_still" })
            XCTAssertEqual(shot.image.width, Int(options.outputSize.width))
            XCTAssertEqual(shot.image.height, Int(options.outputSize.height))
            try XCTUnwrap(UIImage(cgImage: shot.image).pngData()).write(to: dailyPerfDirectory.appendingPathComponent("offline-reference-\(mobile).png"))
        }
    }

    func testSpecializedNormal2DPhases() async throws {
        try await measureDailyNormalShotPhases(fps:.fps60,trials:2,specialized:true)
    }
    func testSpecializedNormal3DPhases() async throws {
        try await measureDailyNormalShotPhases(fps:.fps60,mode:.perspective3D,trials:2,specialized:true)
    }

    func testSpecialized2DDeviceCost() async throws {
        try await measureDailyRenderAblations(samplingComparison:false,specializedMode:2)
    }
    func testSpecialized3DDeviceCost() async throws {
        try await measureDailyRenderAblations(samplingComparison:false,specializedMode:3)
    }

    // Two bracketed pairs for the current bottleneck, without unrelated variants.
    func testDailyShadow2DDeviceCost() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, specializedMode: 2,
                                              specializedProfiles: ["A", "S", "A", "S", "A"])
    }
    func testDailyShadow3DDeviceCost() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, specializedMode: 3,
                                              specializedProfiles: ["A", "S", "A", "S", "A"])
    }

    func testSpecializedReflectionVisuals() throws {
        try dailyPerfGate()
        let root = dailyPerfDirectory.appendingPathComponent("specialized-reflection")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        for style in RoomStyle.allCases {
            for pose in ["2d", "3d", "closeup", "grazing", "drop"] {
                for variant in ["A", "R"] {
                    let s = try scene(mobile: true)
                    s.installReferenceRoom(style: style)
                    let ball = try XCTUnwrap(s.cueBallNode)
                    let y = s.surfaceY + AngleSceneCalculator.ballRadius
                    // Legal disjoint cue/solid/stripe positions, deterministic orientation.
                    ball.position = SCNVector3(-0.45, y, 0)
                    s.allBallNodes["_3"]?.position = SCNVector3(-0.30, y, 0.04)
                    if let stripe = s.allBallNodes["_13"] {
                        stripe.isHidden = false; stripe.opacity = 1
                        stripe.position = SCNVector3(-0.15, y, -0.05)
                    }
                    if pose == "2d" {
                        s.setCameraMode(.topDown2DRotated, animated: false)
                        s.cameraRig?.applyTopDown2DRotated()
                    } else {
                        s.setCameraMode(.perspective3D, animated: false)
                        if pose != "3d" {
                            s.cameraNode.position = SCNVector3(-0.5, s.surfaceY + (pose == "grazing" ? 0.08 : 0.28), 0.6)
                            s.cameraNode.look(at: SCNVector3(-0.3, y, 0))
                        }
                    }
                    if variant == "R" { try applySpecializedReflection(to: s) }
                    let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
                    renderer.scene = s; renderer.pointOfView = s.cameraNode; renderer.delegate = s.contactOcclusion
                    for frame in 0..<6 {
                        ball.position = SCNVector3(-0.45 + Float(frame)*0.006, y - (pose == "drop" ? Float(frame)*0.025 : 0), 0)
                        ball.simdOrientation = simd_quatf(angle: Float(frame)*0.21, axis: SIMD3(0,0,1))
                        SCNTransaction.flush()
                        let shot = renderer.snapshot(atTime: Double(frame)/60, with: CGSize(width: 600,height: 1000), antialiasingMode: .multisampling4X)
                        try XCTUnwrap(shot.pngData()).write(to: root.appendingPathComponent("\(style.rawValue)-\(pose)-\(variant)-\(frame).png"))
                    }
                }
            }
        }
    }
}

// Diagnostic ablations only: E/EL deliberately omit reflection cues and are not shipping quality.
extension RenderQualityV62Tests {
    func testReflectionBreakdown2D() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, specializedMode: 2, reflectionBreakdown: true)
    }
    func testReflectionBreakdown3D() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, specializedMode: 3, reflectionBreakdown: true)
    }
}

@MainActor
private final class DiagnosticLocalShadowField {
    let texture: MTLTexture
    private let patches: [MTLTexture]
    private let pipeline: MTLRenderPipelineState
    private let extent: Float
    init(device: MTLDevice, root: URL) throws {
        let meta = try JSONSerialization.jsonObject(with: Data(contentsOf: root.appendingPathComponent("lut.json"))) as! [String: Any]
        let first = (meta["cases"] as! [[String: Any]])[0]
        extent = Float(first["extent"] as! Double)
        let pd = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .r16Float, width: 128, height: 128, mipmapped: false)
        pd.usage = .shaderRead; pd.storageMode = .shared
        var inputs = [MTLTexture]()
        for index in [0, 1] {
            let texture = try XCTUnwrap(device.makeTexture(descriptor: pd))
            let data = try Data(contentsOf: root.appendingPathComponent("patch-\(index).r16f"))
            data.withUnsafeBytes { texture.replace(region: MTLRegionMake2D(0, 0, 128, 128), mipmapLevel: 0, withBytes: $0.baseAddress!, bytesPerRow: 256) }
            inputs.append(texture)
        }
        patches = inputs
        let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rg16Float, width: 512, height: 256, mipmapped: false)
        td.usage = [.renderTarget, .shaderRead]; td.storageMode = .private
        texture = try XCTUnwrap(device.makeTexture(descriptor: td))
        let source = """
        #include <metal_stdlib>
        using namespace metal;
        struct Out {float4 position [[position]];float2 uv;};
        vertex Out localVertex(uint id [[vertex_id]],constant float& extent [[buffer(0)]]) {
            float2 p[6]={float2(-1,-1),float2(1,-1),float2(-1,1),float2(-1,1),float2(1,-1),float2(1,1)};
            return {float4(p[id]*extent/float2(1.27,0.635),0,1),p[id]*0.5+0.5};
        }
        fragment half2 localFragment(Out in [[stage_in]],texture2d<float> p0 [[texture(0)]],texture2d<float> p1 [[texture(1)]]) {
            constexpr sampler s(coord::normalized,address::clamp_to_edge,filter::linear);
            return half2(1.0-p0.sample(s,in.uv).r,1.0-p1.sample(s,in.uv).r);
        }
        """
        let library = try device.makeLibrary(source: source, options: nil)
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "localVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "localFragment")
        descriptor.colorAttachments[0].pixelFormat = .rg16Float
        pipeline = try device.makeRenderPipelineState(descriptor: descriptor)
    }
    func prepare(device: MTLDevice) throws {
        let queue = try XCTUnwrap(device.makeCommandQueue())
        let command = try XCTUnwrap(queue.makeCommandBuffer())
        encode(into: command)
        command.commit(); command.waitUntilCompleted()
        XCTAssertEqual(command.status, .completed)
    }
    func encode(into command: MTLCommandBuffer) {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear; pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColorMake(1, 1, 1, 1)
        guard let encoder = command.makeRenderCommandEncoder(descriptor: pass) else { return }
        encoder.setRenderPipelineState(pipeline)
        var value = extent
        encoder.setVertexBytes(&value, length: 4, index: 0)
        encoder.setFragmentTexture(patches[0], index: 0); encoder.setFragmentTexture(patches[1], index: 1)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 6)
        encoder.endEncoding()
    }
}
extension RenderQualityV62Tests {
    func testLocalShadowPrototype2D() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, specializedMode: 2, localShadowPrototype: true)
    }
    func testLocalShadowPrototype3D() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, specializedMode: 3, localShadowPrototype: true)
    }
}

// Attribution-only diagnostics: G adds an unused producer; C consumes a field baked
// before timing; L produces and consumes every frame. C is valid only for this static fixture.
extension RenderQualityV62Tests {
    func testRenderCostAttribution2D() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, specializedMode: 2, localShadowPrototype: true, costAttribution: true)
    }
    func testRenderCostAttribution3D() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, specializedMode: 3, localShadowPrototype: true, costAttribution: true)
    }
}

extension RenderQualityV62Tests {
    func testProductionBoardCoverage2D() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, specializedMode: 2, costAttribution: true, coverageOnly: true)
    }
    func testProductionBoardCoverage3D() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, specializedMode: 3, costAttribution: true, coverageOnly: true)
    }
}

extension RenderQualityV62Tests {
    func testCurrentGPUCostRanking3D() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, completeAudit: true, rankingMode: 3)
    }
    func testCurrentGPUCostRanking2D() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, completeAudit: true, rankingMode: 2)
    }
}

extension RenderQualityV62Tests {
    func testCurrentCPUWorkloadRanking2D() async throws {
        try await measureDailyNormalShotPhases(fps: .fps60, mode: .topDown2DRotated, trials: 2, includesAim: true)
    }
    func testCurrentCPUWorkloadRanking3D() async throws {
        try await measureDailyNormalShotPhases(fps: .fps60, mode: .perspective3D, trials: 2, includesAim: true)
    }
}


extension RenderQualityV62Tests {
    /// Removals attribute residual cost; neither removal is a shippable visual change.
    func testCombinedClothResidualCost3D() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, completeAudit: true,
                                            rankingMode: 3, combinedClothAudit: true)
    }
}

extension RenderQualityV62Tests {
    /// Separate native light output from material-input interpretation before replacing PBR.
    func testCombinedClothLightingOutputIsolation() throws {
        try dailyPerfGate()
        let s = try scene(mobile: true, profile: .combined)
        let result = BreakSimulator.breakShot(rack: RackLayout.make(.chineseEightBall, seed: 52), power: 8)
        XCTAssertTrue(result.settled)
        s.hideAllBalls()
        for (key, p) in result.board.onTable {
            s.showBall(key: key, scenePosition: PositionPlayShotSolver.scenePoint(p, surfaceY: s.surfaceY))
        }
        var cloth = [SCNMaterial](), seen = Set<ObjectIdentifier>()
        s.tableNode?.enumerateHierarchy { node, _ in
            for m in node.geometry?.materials ?? [] where m.name == "TaiNi" && seen.insert(ObjectIdentifier(m)).inserted { cloth.append(m) }
        }
        XCTAssertFalse(cloth.isEmpty)
        try writeDailyPerf(cloth.map { ["roughnessType": String(describing: type(of: $0.roughness.contents as Any)), "roughness": String(describing: $0.roughness.contents), "intensity": $0.roughness.intensity, "mappingChannel": $0.roughness.mappingChannel, "mipFilter": $0.roughness.mipFilter.rawValue, "minFilter": $0.roughness.minificationFilter.rawValue, "anisotropy": $0.roughness.maxAnisotropy] as [String: Any] }, "rs-light-input-bindings")
        let programs = cloth.map { $0.shaderModifiers }
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = s; renderer.pointOfView = s.cameraNode; renderer.delegate = s.contactOcclusion
        let size = CGSize(width: 588, height: 1000)
        func rgba(_ image: UIImage) throws -> [UInt8] {
            let cg = try XCTUnwrap(image.cgImage)
            var bytes = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
            try bytes.withUnsafeMutableBytes { raw in
                let ctx = try XCTUnwrap(CGContext(data: raw.baseAddress, width: cg.width, height: cg.height,
                    bitsPerComponent: 8, bytesPerRow: cg.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                ctx.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
            }
            return bytes
        }
        var rows = [[String: Any]]()
        for (pose, mode) in [("2d", AngleTrainingScene.CameraMode.topDown2DRotated), ("3d", .perspective3D)] {
            s.setCameraMode(mode, animated: false)
            s.cameraRig?.fitRotatedTable(viewSize: size)
            if mode != .perspective3D { s.cameraRig?.applyTopDown2DRotated() }
            let variants = ["reference", "pbr-emission", "lambert-emission", "constant-emission", "constant", "constant-inputs-emission", "constant-bound-emission", "pbr-roughness", "constant-roughness", "pbr-ao", "constant-ao", "pbr-normal", "constant-normal", "reference-repeat"]
            func configure(_ variant: String) {
                for (m, original) in zip(cloth, programs) {
                    m.shaderModifiers = original
                    m.lightingModel = variant.hasPrefix("constant") ? .constant : variant.hasPrefix("lambert") ? .lambert : .physicallyBased
                    if variant == "constant-bound-emission" {
                        do { try MobileReferenceLighting.applyClothLightingPrototype(to: m) }
                        catch { XCTFail("Installable prototype failed: \(error)") }
                    }
                    if variant == "constant-inputs-emission" {
                        m.shaderModifiers?[.surface] = original?[.surface]?.replacingOccurrences(of: "#pragma body", with: "#pragma body\n_surface.roughness=1.0; _surface.ambientOcclusion=1.0;")
                    }
                    if variant.hasSuffix("-roughness") {
                        m.shaderModifiers?[.fragment] = "#pragma body\n_output.color.rgb = float3(_surface.roughness);"
                    }
                    if variant.hasSuffix("-ao") {
                        m.shaderModifiers?[.fragment] = "#pragma body\n_output.color.rgb = float3(_surface.ambientOcclusion);"
                    }
                    if variant.hasSuffix("-emission") {
                        m.shaderModifiers?[.fragment] = "#pragma body\n_output.color.rgb = _surface.emission.rgb;"
                    }
                    if variant.hasSuffix("-normal") {
                        m.shaderModifiers?[.fragment] = "#pragma body\n_output.color.rgb = _surface.normal * 0.5 + 0.5;"
                    }
                }
                SCNTransaction.flush()
            }
            // Prepare every pipeline/resource permutation before the bracketing images.
            for variant in variants {
                configure(variant)
                for _ in 0..<3 { _ = renderer.snapshot(atTime: 1, with: size, antialiasingMode: .multisampling4X) }
            }
            var baseline = [UInt8]()
            for variant in variants {
                configure(variant)
                var prior: Data?, shot: UIImage?, stable = false
                for _ in 0..<10 {
                    let next = renderer.snapshot(atTime: 1, with: size, antialiasingMode: .multisampling4X)
                    let data = try XCTUnwrap(next.pngData()); shot = next
                    if data == prior { stable = true; break }; prior = data
                }
                XCTAssertTrue(stable, "Output-isolation image must settle: \(pose)/\(variant)")
                let image = try XCTUnwrap(shot), pixels = try rgba(image)
                if variant == "reference" { baseline = pixels }
                if variant == "reference-repeat" { XCTAssertTrue(pixels == baseline, "Reference pixels changed after candidate cycle") }
                var maxDelta = 0, total = 0, changed = 0
                for i in pixels.indices where i % 4 != 3 {
                    let d = abs(Int(pixels[i]) - Int(baseline[i])); total += d; maxDelta = max(maxDelta, d)
                    if d > 1 { changed += 1 }
                }
                rows.append(["pose": pose, "variant": variant, "maxChannelDelta": maxDelta,
                             "meanChannelDelta": Double(total) / Double(pixels.count / 4 * 3), "channelsOver1": changed])
                try XCTUnwrap(image.pngData()).write(to: dailyPerfDirectory.appendingPathComponent("rs-light-output-\(pose)-\(variant).png"))
            }
        }
        try writeDailyPerf(rows, "rs-light-output-summary")
    }
}


extension RenderQualityV62Tests {
    @discardableResult
    private func requireClothPrototype(_ scene: AngleTrainingScene) throws -> Int {
        var seen = Set<ObjectIdentifier>(), count = 0, valid = true
        scene.tableNode?.enumerateHierarchy { node, _ in
            for m in node.geometry?.materials ?? [] where m.name == "TaiNi" && seen.insert(ObjectIdentifier(m)).inserted {
                count += 1
                valid = valid && m.lightingModel == .constant
                    && (m.shaderModifiers?[.surface]?.contains("texture2d<float> clothRoughness;") == true)
                    && (m.shaderModifiers?[.fragment]?.contains("_surface.emission.rgb") == true)
            }
        }
        guard scene.usesClothLightingPrototype, count > 0, valid else {
            throw NSError(domain: "ClothPrototypeValidation", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "Cloth candidate absent or fell back to reference"])
        }
        return count
    }
    func testClothPrototypeMovingShadow() throws {
        try compareCanopyMovingFrames(clothPrototype: true)
    }
    func testClothPrototypeAimResume() async throws {
        try await measureDailyAimResumeLatency(profile: .combined, clothPrototype: true)
    }
    func testClothPrototypeNormal3DShots() async throws {
        try await measureDailyNormalShotPhases(fps: .fps60, mode: .perspective3D, trials: 2, clothPrototype: true)
    }
    func testClothPrototypeGPU3D() async throws {
        try await measureDailyRenderAblations(samplingComparison: false, completeAudit: true,
            rankingMode: 3, combinedClothAudit: true, clothCandidateComparison: true)
    }
}

extension RenderQualityV62Tests {
    func testTablePageCallbacksDoNotOwnSessionOrScene() {
        weak var releasedVM: PositionPlayViewModel?
        weak var releasedScene: AngleTrainingScene?
        weak var releasedDaily: DailyClearanceController?
        weak var releasedRules: FreePlayRulesSession?
        autoreleasepool {
            let vm = PositionPlayViewModel()
            let daily = DailyClearanceController()
            let rules = FreePlayRulesSession()
            let notices = BTRuleNoticeCenter()
            releasedVM = vm; releasedScene = vm.scene
            releasedDaily = daily; releasedRules = rules
            FreePlayRulesSession.connect(vm: vm, rules: rules, daily: daily, notices: notices,
                mode: .dailyClearance, isEditor: false, isTryout: false)
            XCTAssertNotNil(vm.onShotSettled)
        }
        XCTAssertNil(releasedVM)
        XCTAssertNil(releasedScene)
        XCTAssertNil(releasedDaily)
        XCTAssertNil(releasedRules)
    }

    func testTableReuseKeepsNewSessionCleanAndLiveSessionsIsolated() async throws {
        let cache = TableResourceCache.shared
        cache.purge()
        weak var oldScene: AngleTrainingScene?
        var tableID: ObjectIdentifier?
        try autoreleasepool {
            let first = AngleTrainingScene()
            first.configureDailyClearanceRendering(); first.setupScene(mobileRendering: true)
            oldScene = first
            tableID = ObjectIdentifier(try XCTUnwrap(first.tableNode))
            let markers = first.addPocketMarkers()
            XCTAssertEqual(markers.count, 6)
            first.highlightPocket(markers[1], highlighted: true)
            first.applyClothColor(.burgundy); first.applyTableStyle(.blossom, showsSights: false)
            first.showBall(key: "_8", scenePosition: SCNVector3(0.3, first.surfaceY + BallPhysics.radius, -0.2))
            first.setCameraMode(.perspective3D, animated: false)
            first.setupVisualizationNodes(); first.setTableGridVisible(true)
        }
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertNil(oldScene, "The asset pool must never own a runtime scene")
        XCTAssertNotNil(cache.idleTable)
        let second = AngleTrainingScene()
        second.configureDailyClearanceRendering(); second.setupScene(mobileRendering: true)
        XCTAssertEqual(ObjectIdentifier(try XCTUnwrap(second.tableNode)), tableID)
        XCTAssertTrue(second.visibleBalls().isEmpty)
        XCTAssertEqual(second.currentCameraMode, .topDown2D)
        XCTAssertFalse(second.hasPerspectiveView)
        XCTAssertEqual(second.installedClothColor, .green)
        XCTAssertEqual(second.installedTableStyle, .defaultStyle)
        XCTAssertTrue(second.showsTableSights)
        XCTAssertEqual(second.addPocketMarkers().count, 6)
        XCTAssertTrue(second.addPocketMarkers().compactMap { $0 as? PocketLeatherMarker }.allSatisfy { $0.style == .original })
        XCTAssertNil(second.ghostBallNode)
        let third = AngleTrainingScene()
        third.configureDailyClearanceRendering(); third.setupScene(mobileRendering: true)
        XCTAssertFalse(third.tableNode === second.tableNode)
        XCTAssertFalse(third.cueBallNode === second.cueBallNode)
        second.showBall(key: "_8", scenePosition: SCNVector3(0.4, second.surfaceY + BallPhysics.radius, 0.1))
        second.allBallNodes["_8"]?.simdOrientation = simd_quatf(angle: 0.7, axis: SIMD3(0, 1, 0))
        let position = second.allBallNodes["_8"]!.simdPosition
        let pose = second.allBallNodes["_8"]!.simdOrientation.vector
        NotificationCenter.default.post(name: UIApplication.didReceiveMemoryWarningNotification, object: nil)
        XCTAssertNil(cache.idleTable)
        XCTAssertEqual(second.allBallNodes["_8"]!.simdPosition, position)
        XCTAssertEqual(second.allBallNodes["_8"]!.simdOrientation.vector, pose)
        XCTAssertTrue(third.visibleBalls().isEmpty)
    }

    func testTableIdleExpiryAndEvictionCannotResurrectOldLease() throws {
        // This budget is deliberately independent of earlier playback tests'
        // UIWindow/renderer lifetimes. Actual scene deinit is checked separately.
        let cache = TableResourceCache()
        let scene = AngleTrainingScene(); scene.setupScene(mobileRendering: true)
        let table = AngleTrainingScene.ReusableTable(scene: scene, key: "expiry-fixture")
        let oldGeneration = cache.acquire()
        cache.expireIfIdle(generation: oldGeneration)
        XCTAssertEqual(cache.generation, oldGeneration, "An active scene prevents idle eviction")
        XCTAssertEqual(cache.activeScenes, 1)
        cache.purge()
        cache.release(table, generation: oldGeneration)
        XCTAssertEqual(cache.activeScenes, 0)
        XCTAssertNil(cache.idleTable, "Pre-warning leases must not repopulate the evicted pool")
        let newGeneration = cache.acquire()
        cache.release(table, generation: newGeneration)
        XCTAssertNotNil(cache.idleTable)
        cache.expireIfIdle(generation: oldGeneration)
        XCTAssertNotNil(cache.idleTable, "An obsolete timer cannot evict a new cache generation")
        cache.expireIfIdle(generation: newGeneration)
        XCTAssertNil(cache.idleTable)
        XCTAssertEqual(cache.activeScenes, 0)
    }
}

extension RenderQualityV62Tests {
    func testTableReusePreservesPocketThemeAndRoleMaterialsWithoutThemeChanges() async throws {
        TableResourceCache.shared.purge()
        func finishes(_ scene: AngleTrainingScene) -> [String: String] {
            var result: [String: String] = [:]
            for marker in scene.addPocketMarkers() {
                marker.enumerateChildNodes { node, _ in
                    for (index, material) in (node.geometry?.materials ?? []).enumerated() {
                        result["\(marker.name ?? "")/\(node.name ?? "")/\(index)"] = material.shaderModifiers?[.surface] ?? ""
                    }
                }
            }
            return result
        }
        var expected: [String: String] = [:]
        var tableID: ObjectIdentifier?
        autoreleasepool {
            let first = AngleTrainingScene()
            first.configureDailyClearanceRendering(); first.setupScene(mobileRendering: true)
            expected = finishes(first)
            tableID = first.tableNode.map(ObjectIdentifier.init)
        }
        try await Task.sleep(nanoseconds: 50_000_000)
        let second = AngleTrainingScene()
        second.configureDailyClearanceRendering(); second.setupScene(mobileRendering: true)
        XCTAssertEqual(second.tableNode.map(ObjectIdentifier.init), tableID)
        let actual = finishes(second)
        XCTAssertFalse(expected.isEmpty)
        XCTAssertEqual(actual.keys.sorted(), expected.keys.sorted())
        for key in expected.keys {
            XCTAssertEqual(actual[key], expected[key], "Theme and training-role finish changed during reuse: \(key)")
        }
    }

    func testTableReuseRestoresRenderedAppearanceAfterThemeChanges() async throws {
        let cache = TableResourceCache.shared
        cache.purge()
        defer { cache.purge() }
        func snapshot(_ scene: AngleTrainingScene) throws -> UIImage {
            let rig = try XCTUnwrap(scene.cameraRig)
            rig.viewportSize = CGSize(width: 640, height: 360)
            scene.setCameraMode(.perspective3D, animated: false)
            XCTAssertTrue(rig.observeWholeTable(yaw: .pi / 2))
            rig.snapToTarget()
            let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
            renderer.scene = scene; renderer.pointOfView = scene.cameraNode
            renderer.delegate = scene.contactOcclusion
            renderer.autoenablesDefaultLighting = false
            defer { renderer.scene = nil; renderer.pointOfView = nil; renderer.delegate = nil }
            for _ in 0..<3 { _ = renderer.snapshot(atTime: 0, with: rig.viewportSize, antialiasingMode: .multisampling4X) }
            return renderer.snapshot(atTime: 0, with: rig.viewportSize, antialiasingMode: .multisampling4X)
        }
        var reference: UIImage!
        var firstID: ObjectIdentifier?
        try autoreleasepool {
            let first = AngleTrainingScene()
            first.configureDailyClearanceRendering(); first.setupScene(mobileRendering: true)
            _ = first.addPocketMarkers()
            firstID = ObjectIdentifier(try XCTUnwrap(first.tableNode))
            reference = try snapshot(first)
            first.applyTableStyle(.ivory, showsSights: false)
            first.applyClothColor(.burgundy)
        }
        try await Task.sleep(nanoseconds: 50_000_000)
        let second = AngleTrainingScene()
        second.configureDailyClearanceRendering(); second.setupScene(mobileRendering: true)
        _ = second.addPocketMarkers()
        XCTAssertEqual(ObjectIdentifier(try XCTUnwrap(second.tableNode)), firstID)
        let reused = try snapshot(second)
        let referenceImage = try XCTUnwrap(reference)
        for (name, image) in [("table-reuse-fresh", referenceImage), ("table-reuse-restored", reused)] {
            let attachment = XCTAttachment(data: try XCTUnwrap(image.pngData()), uniformTypeIdentifier: "public.png")
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        func pixels(_ image: UIImage) throws -> [UInt8] {
            let cg = try XCTUnwrap(image.cgImage)
            var bytes = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
            try bytes.withUnsafeMutableBytes { buffer in
                let context = try XCTUnwrap(CGContext(data: buffer.baseAddress, width: cg.width, height: cg.height,
                    bitsPerComponent: 8, bytesPerRow: cg.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                context.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
            }
            return bytes
        }
        let a = try pixels(reference), b = try pixels(reused)
        XCTAssertEqual(a.count, b.count)
        let mean = zip(a, b).reduce(0.0) { $0 + abs(Double($1.0) - Double($1.1)) } / Double(a.count)
        print("TableReuse rendered pixel mean absolute difference: \(mean)")
        XCTAssertLessThan(mean, 0.5, "Reusing a table must restore its original rendering, including cloth and rail finishes")
    }
}


// Resource ownership and lossless export regression coverage.
extension RenderQualityV62Tests {
    func testBoundedImageCacheEvictionKeepsBorrowedImageValid() throws {
        let cache = TableAssetImageCache(byteLimit: 4 * 16 * 16)
        func make(_ color: UIColor) -> UIImage {
            let format = UIGraphicsImageRendererFormat(); format.scale = 1
            return UIGraphicsImageRenderer(size: CGSize(width: 16, height: 16), format: format).image { c in
                color.setFill(); c.fill(CGRect(x: 0, y: 0, width: 16, height: 16))
            }
        }
        let image = try XCTUnwrap(cache.image(for: "first") { make(.red) })
        var reloaded = false
        XCTAssertTrue(cache.image(for: "first") { reloaded = true; return nil } === image)
        XCTAssertFalse(reloaded)
        _ = cache.image(for: "second") { make(.blue) }
        XCTAssertLessThanOrEqual(cache.retainedBytes, 4 * 16 * 16)
        cache.reset()
        XCTAssertEqual(cache.retainedBytes, 0)
        XCTAssertNotNil(image.cgImage, "Evicting the store cannot invalidate a borrowed image")
    }

    func testLosslessSpoolPreservesPixelsSamplingAndGIFAndCleansUp() throws {
        var directory: URL!
        try autoreleasepool {
            let spool = try LosslessFrameSpool(); directory = spool.directory
            let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
            var originals: [CGImage] = []
            for i in 0..<17 {
                var bytes = [UInt8](repeating: 0, count: 8 * 8 * 4)
                for j in stride(from: 0, to: bytes.count, by: 4) {
                    bytes[j] = UInt8(i * 13); bytes[j + 1] = UInt8(j % 255)
                    bytes[j + 2] = 70; bytes[j + 3] = 255
                }
                let provider = try XCTUnwrap(CGDataProvider(data: Data(bytes) as CFData))
                let image = try XCTUnwrap(CGImage(width: 8, height: 8, bitsPerComponent: 8, bitsPerPixel: 32,
                    bytesPerRow: 32, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                    provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent))
                originals.append(image); try spool.append(image)
            }
            func pixels(_ image: CGImage) throws -> Data {
                let c = try XCTUnwrap(CGContext(data: nil, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 32,
                    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                c.draw(image, in: CGRect(x: 0, y: 0, width: 8, height: 8))
                return Data(bytes: try XCTUnwrap(c.data), count: 256)
            }
            let sampled = try spool.sampledImages(frameCount: 5)
            XCTAssertEqual(sampled.count, 5)
            for (n, index) in [0,4,8,12,16].enumerated() {
                XCTAssertEqual(try pixels(sampled[n]), try pixels(originals[index]))
            }
            let old = spool.directory.appendingPathComponent("array.gif")
            let new = spool.directory.appendingPathComponent("stream.gif")
            let legacy = try XCTUnwrap(CGImageDestinationCreateWithURL(old as CFURL, "com.compuserve.gif" as CFString, originals.count, nil))
            CGImageDestinationSetProperties(legacy, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
            for image in originals {
                CGImageDestinationAddImage(legacy, image, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 1.0 / 12.0]] as CFDictionary)
            }
            XCTAssertTrue(CGImageDestinationFinalize(legacy))
            try GIFEncoder.encode(frameCount: spool.count, to: new) { try spool.image(at: $0) }
            let a = try XCTUnwrap(CGImageSourceCreateWithURL(old as CFURL, nil))
            let b = try XCTUnwrap(CGImageSourceCreateWithURL(new as CFURL, nil))
            XCTAssertEqual(CGImageSourceGetCount(a), 17); XCTAssertEqual(CGImageSourceGetCount(b), 17)
            XCTAssertEqual((CGImageSourceCopyProperties(a, nil) as NSDictionary?)?[kCGImagePropertyGIFDictionary] as? NSDictionary,
                           (CGImageSourceCopyProperties(b, nil) as NSDictionary?)?[kCGImagePropertyGIFDictionary] as? NSDictionary)
            for i in 0..<17 {
                XCTAssertEqual(try pixels(XCTUnwrap(CGImageSourceCreateImageAtIndex(a, i, nil))),
                               try pixels(XCTUnwrap(CGImageSourceCreateImageAtIndex(b, i, nil))))
                let pa = CGImageSourceCopyPropertiesAtIndex(a, i, nil) as NSDictionary?
                let pb = CGImageSourceCopyPropertiesAtIndex(b, i, nil) as NSDictionary?
                XCTAssertEqual(pa?[kCGImagePropertyGIFDictionary] as? NSDictionary, pb?[kCGImagePropertyGIFDictionary] as? NSDictionary)
            }
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory.path))
    }

    func testPlainExportSceneLeaseAndPurgePreserveLiveBallState() async throws {
        // Drain releases queued by the previous main-actor rendering test.
        try await Task.sleep(nanoseconds: 50_000_000)
        let cache = TableResourceCache.shared
        cache.purge()
        let count = cache.activeScenes
        weak var released: AngleTrainingScene?
        autoreleasepool {
            let scene = AngleTrainingScene(); released = scene
            scene.setupScene(enhancedRendering: false, mobileRendering: false)
            XCTAssertEqual(cache.activeScenes, count + 1)
            scene.showBall(key: "_8", scenePosition: SCNVector3(0.3, scene.surfaceY + BallPhysics.radius, -0.2))
            let ball = scene.allBallNodes["_8"]!
            ball.simdOrientation = simd_quatf(angle: 0.7, axis: SIMD3(0, 1, 0))
            let position = ball.simdPosition, rotation = ball.simdOrientation.vector
            cache.purge()
            XCTAssertEqual(ball.simdPosition, position); XCTAssertEqual(ball.simdOrientation.vector, rotation)
            XCTAssertFalse(ball.isHidden)
        }
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertNil(released)
        XCTAssertEqual(cache.activeScenes, count)
    }
}


extension RenderQualityV62Tests {
    func testWorkerSceneLeaseAndExportFailureCleanup() async throws {
        let count = TableResourceCache.shared.activeScenes
        let ready = expectation(description: "worker scene acquired")
        let release = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .userInitiated).async {
            autoreleasepool {
                let scene = AngleTrainingScene()
                scene.setupScene(enhancedRendering: false, mobileRendering: false)
                ready.fulfill()
                _ = release.wait(timeout: .now() + 10)
                withExtendedLifetime(scene) {}
            }
        }
        await fulfillment(of: [ready], timeout: 15)
        XCTAssertEqual(TableResourceCache.shared.activeScenes, count + 1)
        TableResourceCache.shared.purge()
        release.signal()
        try await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertEqual(TableResourceCache.shared.activeScenes, count)

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let destination = directory.appendingPathComponent("previous.gif")
        let previous = Data("existing output must survive a failed export".utf8)
        try previous.write(to: destination)
        XCTAssertThrowsError(try GIFEncoder.encode(frameCount: 4, to: destination) { _ in throw CancellationError() })
        XCTAssertEqual(try Data(contentsOf: destination), previous)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: directory.path), ["previous.gif"])
        var spoolPath: URL!
        XCTAssertThrowsError(try autoreleasepool {
            let spool = try LosslessFrameSpool(); spoolPath = spool.directory
            throw CancellationError()
        })
        XCTAssertFalse(FileManager.default.fileExists(atPath: spoolPath.path))
    }
}

extension RenderQualityV62Tests {
    func testResourceAppearanceMatrixPreservesBallState() throws {
        let path = ProcessInfo.processInfo.environment["TABLE_RESOURCE_VISUAL_DIR"]
            ?? URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
                .appendingPathComponent("output/resource-visual").path
        let folder = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let defaults = UserDefaults.standard
        let oldCue = defaults.object(forKey: CueStyle.preferenceKey)
        let oldSticker = defaults.object(forKey: BallStickerStyle.preferenceKey)
        defaults.set(CueStyle.inkDragon.rawValue, forKey: CueStyle.preferenceKey)
        defaults.set(BallStickerStyle.badge.rawValue, forKey: BallStickerStyle.preferenceKey)
        defer { defaults.set(oldCue, forKey: CueStyle.preferenceKey); defaults.set(oldSticker, forKey: BallStickerStyle.preferenceKey) }
        TableResourceCache.shared.purge()
        for pipeline in ["live", "legacy", "plain", "studio"] {
            try autoreleasepool {
                let scene = AngleTrainingScene()
                if pipeline == "live" { scene.configureReferenceTableRendering() }
                scene.setupScene(enhancedRendering: pipeline == "studio", mobileRendering: pipeline == "live" || pipeline == "legacy", roomStyle: .tournament)
                scene.hideAllBalls()
                for number in 0...15 {
                    let key = number == 0 ? PositionPlayBall.cueKey : "_\(number)"
                    let p = SCNVector3(Float(number % 4) * 0.23 - 0.36, scene.surfaceY + BallPhysics.radius, Float(number / 4) * 0.19 - 0.28)
                    scene.showBall(key: key, scenePosition: p)
                    scene.allBallNodes[key]?.simdOrientation = simd_quatf(angle: Float(number) * 0.23, axis: SIMD3(0, 1, 0))
                }
                let poses = scene.allBallNodes.mapValues { ($0.simdPosition, $0.simdOrientation.vector, $0.isHidden, $0.simdScale) }
                let rig = try XCTUnwrap(scene.cameraRig)
                rig.viewportSize = CGSize(width: 960, height: 640)
                let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
                renderer.scene = scene; renderer.pointOfView = scene.cameraNode
                renderer.delegate = scene.contactOcclusion; renderer.autoenablesDefaultLighting = false
                defer { renderer.scene = nil; renderer.pointOfView = nil; renderer.delegate = nil }
                func save(_ name: String) throws {
                    for _ in 0..<3 { _ = renderer.snapshot(atTime: 0, with: rig.viewportSize, antialiasingMode: .multisampling4X) }
                    let image = renderer.snapshot(atTime: 0, with: rig.viewportSize, antialiasingMode: .multisampling4X)
                    try XCTUnwrap(image.pngData()).write(to: folder.appendingPathComponent(pipeline + "-" + name + ".png"))
                    for (key, pose) in poses {
                        let node = try XCTUnwrap(scene.allBallNodes[key])
                        XCTAssertEqual(node.simdPosition, pose.0); XCTAssertEqual(node.simdOrientation.vector, pose.1)
                        XCTAssertEqual(node.isHidden, pose.2); XCTAssertEqual(node.simdScale, pose.3)
                    }
                }
                for style in TableStyle.allCases {
                    scene.applyTableStyle(style, showsSights: true)
                    scene.setCameraMode(.perspective3D, animated: false)
                    XCTAssertTrue(rig.observeWholeTable(yaw: .pi / 2)); rig.snapToTarget()
                    try save(style.rawValue + "-3d")
                    scene.setCameraMode(.topDown2D, animated: false)
                    rig.topDownOrthographicScale = 0.9; rig.applyTopDown2D()
                    try save(style.rawValue + "-2d")
                }
                if pipeline == "live" {
                    scene.setCameraMode(.perspective3D, animated: false)
                    XCTAssertTrue(rig.observeWholeTable(yaw: .pi / 2)); rig.snapToTarget()
                    for style in BallStickerStyle.allCases {
                        scene.applyBallStickerStyle(style); try save("sticker-" + style.rawValue)
                    }
                    for style in CueStyle.allCases {
                        XCTAssertTrue(scene.cueStick?.applyStyle(style) == true)
                        let cue = try XCTUnwrap(scene.allBallNodes[PositionPlayBall.cueKey])
                        scene.updateCueStick(cueBallPosition: cue.position, aimDirection: SCNVector3(1, 0, 0))
                        try save("cue-" + style.rawValue)
                    }
                }
            }
        }
    }
}

extension RenderQualityV62Tests {
    func testSharedCueImagesAndUVCacheKeepMaterialsAndBallPosesIndependent() throws {
        CueStyleModel.resetCache(); BallStickerAppearance.resetCache()
        let a = SCNMaterial(); a.name = "White_Wood"
        let b = SCNMaterial(); b.name = "White_Wood"
        XCTAssertTrue(CueStyleModel.apply(.inkDragon, to: [a]))
        XCTAssertTrue(CueStyleModel.apply(.heritage, to: [b]))
        XCTAssertTrue(try XCTUnwrap(a.roughness.contents as? UIImage) === XCTUnwrap(b.roughness.contents as? UIImage))
        XCTAssertFalse(try XCTUnwrap(a.diffuse.contents as? UIImage) === XCTUnwrap(b.diffuse.contents as? UIImage))
        let borrowed = try XCTUnwrap(a.roughness.contents as? UIImage)
        XCTAssertLessThanOrEqual(CueStyleModel.retainedImageBytes, 48 * 1024 * 1024)
        CueStyleModel.resetCache()
        XCTAssertEqual(CueStyleModel.retainedImageBytes, 0); XCTAssertNotNil(borrowed.cgImage)
        let first = try XCTUnwrap(TableModelLoader.loadTable())
        let second = try XCTUnwrap(TableModelLoader.loadTable())
        XCTAssertTrue(BallStickerAppearance.apply(.badge, to: first.ballNodes))
        XCTAssertTrue(BallStickerAppearance.apply(.badge, to: second.ballNodes))
        func geometry(_ node: SCNNode) -> SCNGeometry? {
            if let g = node.geometry { return g }
            return node.childNodes.compactMap(geometry).first
        }
        let left = try XCTUnwrap(geometry(XCTUnwrap(first.ballNodes["_8"])))
        let right = try XCTUnwrap(geometry(XCTUnwrap(second.ballNodes["_8"])))
        XCTAssertFalse(left === right); XCTAssertFalse(left.firstMaterial === right.firstMaterial)
        XCTAssertEqual(left.sources.map(\.data), right.sources.map(\.data))
        XCTAssertEqual(left.elements.map(\.data), right.elements.map(\.data))
        let previous = right.firstMaterial?.diffuse.contents as? UIImage
        left.firstMaterial?.diffuse.contents = UIColor.magenta
        XCTAssertTrue(right.firstMaterial?.diffuse.contents as? UIImage === previous)
        first.ballNodes["_8"]?.position.x += 0.2
        XCTAssertNotEqual(first.ballNodes["_8"]?.position.x, second.ballNodes["_8"]?.position.x)
        XCTAssertGreaterThan(BallStickerAppearance.retainedUVBytes, 0)
        XCTAssertLessThanOrEqual(BallStickerAppearance.retainedUVBytes, 64 * 1024 * 1024)
        BallStickerAppearance.resetCache()
        XCTAssertEqual(BallStickerAppearance.retainedUVBytes, 0)
        XCTAssertFalse(right.sources.isEmpty)
    }
}

extension RenderQualityV62Tests {
    func testNamedRecipesAndExtractionPreserveGeometryAndAuthoredBoard() throws {
        var options = SequenceVideoExporter.Options.teaching()
        XCTAssertEqual(options.resolvedRenderRecipe, .plainLegacy)
        options.useAppAppearance = true
        XCTAssertEqual(options.resolvedRenderRecipe, .liveReference)
        options.renderRecipe = .legacyMobile
        XCTAssertEqual(options.resolvedRenderRecipe, .legacyMobile)
        XCTAssertEqual(SequenceVideoExporter.Options.tutorialStills().resolvedRenderRecipe, .liveReference)
        var firstBounds: SCNVector3?
        for recipe in [TableRenderRecipe.liveReference, .legacyMobile, .plainLegacy, .teachingPlain, .studioLegacy] {
            autoreleasepool {
                let scene = AngleTrainingScene(); scene.setupScene(recipe: recipe)
                XCTAssertEqual(scene.declaredRenderRecipe, recipe)
                if recipe == .liveReference {
                    XCTAssertEqual(scene.renderingProfile, .reflection)
                    XCTAssertEqual(scene.cameraNode.camera!.exposureOffset, -0.1, accuracy: 0.000001)
                } else if recipe == .legacyMobile {
                    XCTAssertEqual(scene.renderingProfile, .reference)
                    XCTAssertEqual(scene.cameraNode.camera!.exposureOffset, -0.45, accuracy: 0.000001)
                }
                let bound = scene.tableNode!.boundingBox.max
                if let expected = firstBounds { XCTAssertEqual(bound.x, expected.x); XCTAssertEqual(bound.z, expected.z) }
                else { firstBounds = bound }
            }
        }
        let vm = BallExtractionViewModel()
        vm.marks = [.init(key: PositionPlayBall.cueKey, uv: CGPoint(x: 0.4, y: 0.4)),
                    .init(key: "_8", uv: CGPoint(x: 0.6, y: 0.55))]
        let expected = vm.snapshotFromMarks()
        vm.enterConfirm()
        XCTAssertEqual(vm.scene.declaredRenderRecipe, .liveReference)
        XCTAssertEqual(vm.scene.renderingProfile, .reflection)
        XCTAssertTrue(vm.scene.cameraNode.camera?.usesOrthographicProjection == true)
        let actual = vm.currentSnapshot()
        XCTAssertEqual(Set(actual.onTable.keys), Set(expected.onTable.keys))
        for (key, point) in expected.onTable {
            let actualPoint = try XCTUnwrap(actual.onTable[key])
            XCTAssertEqual(actualPoint.x, point.x, accuracy: 0.000001)
            XCTAssertEqual(actualPoint.y, point.y, accuracy: 0.000001)
        }
        let poses = vm.scene.captureBallPoses()
        TableResourceCache.shared.purge()
        for (key, pose) in poses { XCTAssertEqual(vm.scene.allBallNodes[key]?.simdOrientation.vector, pose.vector) }
    }

    func testAppearancePreviewUsesLiveRecipeAndDismantlesItsRenderer() async throws {
        let window = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow))
        func sceneViews(_ view: UIView) -> [SCNView] { (view as? SCNView).map { [$0] } ?? view.subviews.flatMap(sceneViews) }
        for roomOverview in [false, true] {
            let host = UIHostingController(rootView: AppearanceCombinationPreview(label: "test", identifier: "test.appearance", showsRoomOverview: roomOverview))
            host.view.frame = CGRect(x: 0, y: 0, width: 390, height: 300)
            window.addSubview(host.view); host.view.layoutIfNeeded()
            defer { host.view.removeFromSuperview() }
            try await Task.sleep(nanoseconds: 200_000_000)
            let view = try XCTUnwrap(sceneViews(host.view).first)
            let scene = try XCTUnwrap(view.scene as? AngleTrainingScene)
            XCTAssertEqual(scene.declaredRenderRecipe, .liveReference)
            XCTAssertEqual(scene.renderingProfile, .reflection)
            XCTAssertEqual(scene.cameraNode.camera?.usesOrthographicProjection, !roomOverview)
            XCTAssertFalse(view.isPlaying); XCTAssertFalse(view.rendersContinuously)
            let coordinator = AppearanceCombinationPreview.Coordinator()
            AppearanceCombinationPreview.dismantleUIView(view, coordinator: coordinator)
            XCTAssertNil(view.scene)
        }
    }
}

extension RenderQualityV62Tests {
    func testForegroundHotSetSurvivesIdleButWarningAndBackgroundEvict() async throws {
        let cache = TableResourceCache(retainsForegroundHotSet: true)
        let scene = AngleTrainingScene(); scene.setupScene(recipe: .liveReference)
        scene.showBall(key: "_8", scenePosition: SCNVector3(0.2, scene.surfaceY + BallPhysics.radius, 0.3))
        let ball = try XCTUnwrap(scene.allBallNodes["_8"])
        ball.simdOrientation = simd_quatf(angle: 0.8, axis: SIMD3(0, 1, 0))
        let position = ball.simdPosition, pose = ball.simdOrientation.vector
        let table = AngleTrainingScene.ReusableTable(scene: scene, key: "hot-fixture")
        let ticket = cache.acquire(); cache.release(table, generation: ticket)
        cache.expireIfIdle(generation: ticket)
        XCTAssertTrue(cache.idleTable === table)
        XCTAssertEqual(cache.generation, ticket)
        NotificationCenter.default.post(name: UIApplication.didReceiveMemoryWarningNotification, object: nil)
        XCTAssertNil(cache.idleTable)
        cache.release(table, generation: ticket)
        XCTAssertNil(cache.idleTable, "A stale return cannot resurrect the hot table")
        let next = cache.acquire(); cache.release(table, generation: next)
        XCTAssertNotNil(cache.idleTable)
        NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
        XCTAssertNil(cache.idleTable)
        XCTAssertEqual(ball.simdPosition, position); XCTAssertEqual(ball.simdOrientation.vector, pose)
        XCTAssertFalse(ball.isHidden)
        NotificationCenter.default.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        cache.purge()
    }

    func testCancelledWarmupCannotRefillPurgedResources() async throws {
        // The host starts the shared warmer too. Test its actual owner instead
        // of clearing global asset caches from an unrelated cache instance.
        let cache = TableResourceCache.shared
        cache.warmForEntry(); cache.warmForEntry()
        cache.purge()
        let generation = cache.generation
        try await Task.sleep(nanoseconds: 300_000_000)
        XCTAssertEqual(cache.generation, generation)
        XCTAssertNil(cache.idleTable)
        XCTAssertEqual(BallStickerAppearance.retainedImageBytes, 0)
        XCTAssertEqual(BallStickerAppearance.retainedUVBytes, 0)
        XCTAssertEqual(CueStyleModel.retainedImageBytes, 0)
        // A fresh request is still allowed after cancellation; its resources
        // must remain independent from a live scene's ball state.
        cache.warmForEntry()
        try await Task.sleep(nanoseconds: 500_000_000)
        cache.purge()
        try await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(BallStickerAppearance.retainedImageBytes, 0)
        XCTAssertEqual(BallStickerAppearance.retainedUVBytes, 0)
    }
}


extension RenderQualityV62Tests {
    private func assertStreamingGIFMatchesLegacy(_ frames: [CGImage]) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let old = directory.appendingPathComponent("legacy.gif"), new = directory.appendingPathComponent("mapped.gif")
        let destination = try XCTUnwrap(CGImageDestinationCreateWithURL(old as CFURL,
            "com.compuserve.gif" as CFString, frames.count, nil))
        CGImageDestinationSetProperties(destination, [kCGImagePropertyGIFDictionary:
            [kCGImagePropertyGIFLoopCount: 3]] as CFDictionary)
        for frame in frames {
            CGImageDestinationAddImage(destination, frame, [kCGImagePropertyGIFDictionary:
                [kCGImagePropertyGIFDelayTime: 0.12]] as CFDictionary)
        }
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        try GIFEncoder.encode(frames: frames, to: new, frameDelay: 0.12, loop: 3)
        let a = try XCTUnwrap(CGImageSourceCreateWithURL(old as CFURL, nil))
        let b = try XCTUnwrap(CGImageSourceCreateWithURL(new as CFURL, nil))
        XCTAssertEqual(CGImageSourceGetCount(a), frames.count); XCTAssertEqual(CGImageSourceGetCount(b), frames.count)
        XCTAssertEqual((CGImageSourceCopyProperties(a, nil) as NSDictionary?)?[kCGImagePropertyGIFDictionary] as? NSDictionary,
                       (CGImageSourceCopyProperties(b, nil) as NSDictionary?)?[kCGImagePropertyGIFDictionary] as? NSDictionary)
        func rgba(_ image: CGImage) throws -> Data {
            let context = try XCTUnwrap(CGContext(data: nil, width: image.width, height: image.height,
                bitsPerComponent: 8, bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return Data(bytes: try XCTUnwrap(context.data), count: image.width * image.height * 4)
        }
        for index in frames.indices {
            XCTAssertEqual(try rgba(XCTUnwrap(CGImageSourceCreateImageAtIndex(a, index, nil))),
                           try rgba(XCTUnwrap(CGImageSourceCreateImageAtIndex(b, index, nil))))
            XCTAssertEqual((CGImageSourceCopyPropertiesAtIndex(a, index, nil) as NSDictionary?)?[kCGImagePropertyGIFDictionary] as? NSDictionary,
                           (CGImageSourceCopyPropertiesAtIndex(b, index, nil) as NSDictionary?)?[kCGImagePropertyGIFDictionary] as? NSDictionary)
        }
    }

    func testMappedGIFPreservesTransparencyAndColourAgainstLegacy() throws {
        var frames: [CGImage] = []
        for index in 0..<4 {
            let context = try XCTUnwrap(CGContext(data: nil, width: 64, height: 32,
                bitsPerComponent: 8, bytesPerRow: 256, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.setFillColor(red: CGFloat(index) / 3, green: 0.4, blue: 0.7, alpha: 0.5)
            context.fill(CGRect(x: index * 8, y: 0, width: 32, height: 32))
            context.setFillColor(red: 0.9, green: 0.3, blue: 0.1, alpha: 1)
            context.fill(CGRect(x: 8, y: 8, width: 16, height: 16))
            frames.append(try XCTUnwrap(context.makeImage()))
        }
        try assertStreamingGIFMatchesLegacy(frames)
    }

    func testRealRenderedFramesSurviveLosslessSpoolInLiveAndTeachingRecipes() throws {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        func rgba(_ image: CGImage) throws -> Data {
            let context = try XCTUnwrap(CGContext(data: nil, width: image.width, height: image.height,
                bitsPerComponent: 8, bytesPerRow: image.width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return Data(bytes: try XCTUnwrap(context.data), count: image.width * image.height * 4)
        }
        for recipe: TableRenderRecipe in [.liveReference, .teachingPlain] {
            try autoreleasepool {
                let scene = AngleTrainingScene(); scene.setupScene(recipe: recipe)
                scene.setCameraMode(.topDown2D, animated: false)
                for (i, key) in [PositionPlayBall.cueKey, "_1", "_8", "_15"].enumerated() {
                    scene.showBall(key: key, scenePosition: SCNVector3(Float(i) * 0.17 - 0.25,
                        scene.surfaceY + BallPhysics.radius, 0.1))
                }
                let renderer = SCNRenderer(device: nil, options: nil)
                renderer.scene = scene; renderer.pointOfView = scene.cameraNode
                defer { renderer.pointOfView = nil; renderer.scene = nil }
                let frame = try XCTUnwrap(renderer.snapshot(atTime: 0, with: CGSize(width: 640, height: 360),
                    antialiasingMode: .multisampling4X).cgImage)
                let spool = try LosslessFrameSpool(); try spool.append(frame)
                let decoded = try spool.image(at: 0)
                XCTAssertEqual(frame.width, decoded.width); XCTAssertEqual(frame.height, decoded.height)
                XCTAssertEqual(frame.bitmapInfo, decoded.bitmapInfo)
                XCTAssertEqual(frame.bitsPerComponent, decoded.bitsPerComponent)
                XCTAssertTrue(CFEqual(frame.colorSpace, decoded.colorSpace))
                XCTAssertEqual(frame.dataProvider?.data as Data?, decoded.dataProvider?.data as Data?)
                print("PIXEL-SPOOL recipe=\(recipe) bits=\(frame.bitsPerComponent) pixelBits=\(frame.bitsPerPixel) space=\(String(describing: frame.colorSpace?.name))")
                XCTAssertEqual(try rgba(frame), try rgba(decoded), "Pixel spool changed rendered colours for \(recipe)")
                scene.showBall(key: "_1", scenePosition: SCNVector3(0.31, scene.surfaceY + BallPhysics.radius, -0.35))
                let moved = try XCTUnwrap(renderer.snapshot(atTime: 1, with: CGSize(width: 640, height: 360),
                    antialiasingMode: .multisampling4X).cgImage)
                try assertStreamingGIFMatchesLegacy([frame, moved, decoded])
            }
        }
    }
}

private final class GIFFrameLifetimeCounter {
    private let lock = NSLock()
    private var live = 0
    private var peak = 0
    func allocate() { lock.lock(); live += 1; peak = max(peak, live); lock.unlock() }
    func release() { lock.lock(); live -= 1; lock.unlock() }
    var values: (live: Int, peak: Int) { lock.lock(); defer { lock.unlock() }; return (live, peak) }
}

extension RenderQualityV62Tests {
    func testGIFProducerReleasesDecodedFrameBuffersBeforeFinishingMovie() throws {
        let counter = GIFFrameLifetimeCounter()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("stream.gif")
        try GIFEncoder.encode(frameCount: 90, to: url) { index in
            let size = 320 * 180 * 4
            let buffer = UnsafeMutableRawPointer.allocate(byteCount: size, alignment: 16)
            let bytes = buffer.bindMemory(to: UInt8.self, capacity: size)
            for i in stride(from: 0, to: size, by: 4) {
                bytes[i] = UInt8((i / 4 + index) % 255)
                bytes[i + 1] = UInt8(index * 2); bytes[i + 2] = 90; bytes[i + 3] = 255
            }
            counter.allocate()
            let info = Unmanaged.passRetained(counter).toOpaque()
            guard let provider = CGDataProvider(dataInfo: info, data: buffer, size: size, releaseData: { info, data, _ in
                UnsafeMutableRawPointer(mutating: data).deallocate()
                Unmanaged<GIFFrameLifetimeCounter>.fromOpaque(info!).takeRetainedValue().release()
            }) else {
                buffer.deallocate(); counter.release(); Unmanaged<GIFFrameLifetimeCounter>.fromOpaque(info).release()
                throw GIFEncoder.GIFError.cannotCreateDestination
            }
            return try XCTUnwrap(CGImage(width: 320, height: 180, bitsPerComponent: 8, bitsPerPixel: 32,
                bytesPerRow: 320 * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent))
        }
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        XCTAssertEqual(CGImageSourceGetCount(source), 90)
        print("GIF-FRAME-OWNERSHIP peak=\(counter.values.peak) live=\(counter.values.live) frames=90")
        XCTAssertEqual(counter.values.live, 0)
        XCTAssertLessThanOrEqual(counter.values.peak, 4, "ImageIO must release producer buffers instead of retaining the entire decoded movie")
    }
}

extension RenderQualityV62Tests {
    func testMaterialRecipeDoesNotOwnDecodedSourceAndRestoresAllSettings() async throws {
        weak var source: SCNMaterial?
        let url = try XCTUnwrap(Bundle.main.url(forResource: "WoodCoat_Wood", withExtension: "png"))
        var recipe: TableMaterialRecipe!
        autoreleasepool {
            let material = SCNMaterial(); source = material
            material.name = "Wood"; material.lightingModel = .physicallyBased
            material.diffuse.contents = url
            material.diffuse.contentsTransform = SCNMatrix4MakeScale(2, 3, 1)
            material.diffuse.wrapS = .mirror; material.diffuse.maxAnisotropy = 8
            material.roughness.contents = 0.37; material.clearCoat.contents = 0.4
            material.shaderModifiers = [.surface: "#pragma body\n_surface.roughness *= 0.8;"]
            material.setValue(SCNMaterialProperty(contents: UIColor.green), forKey: "customMap")
            recipe = TableMaterialRecipe(material)
        }
        SCNTransaction.flush()
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertNil(source)
        let a = recipe.make(), b = recipe.make()
        XCTAssertFalse(a === b)
        XCTAssertEqual(a.diffuse.contents as? URL, url)
        XCTAssertEqual(a.diffuse.contentsTransform.m11, 2)
        XCTAssertEqual(a.diffuse.contentsTransform.m22, 3)
        XCTAssertEqual(a.diffuse.wrapS, .mirror); XCTAssertEqual(a.diffuse.maxAnisotropy, 8)
        XCTAssertEqual(a.roughness.contents as? Double, 0.37)
        XCTAssertEqual(a.clearCoat.contents as? Double, 0.4)
        XCTAssertEqual(a.shaderModifiers, b.shaderModifiers)
        XCTAssertNotNil(a.value(forKey: "customMap"))
        a.diffuse.contents = UIColor.red
        XCTAssertEqual(b.diffuse.contents as? URL, url)
        let themed = recipe.make(omittingContents: [\.diffuse])
        XCTAssertNil(themed.diffuse.contents)
        XCTAssertEqual(themed.diffuse.contentsTransform.m11, 2)
        XCTAssertEqual(themed.diffuse.maxAnisotropy, 8)
        XCTAssertEqual(recipe.make().diffuse.contents as? URL, url)
    }

    func testPocketCachedTemplateDoesNotRetainInitialMaterials() async throws {
        PocketLeatherMesh.resetCache()
        weak var original: SCNMaterial?
        try autoreleasepool {
            let model = try XCTUnwrap(TableModelLoader.loadTable())
            model.visualNode.position.y += BTTablePhysics.surfaceY - model.surfaceY
            let extraction = try PocketLeatherMesh.cachedExtraction(from: model.visualNode,
                centers: AngleSceneCalculator.pocketPositions(surfaceY: BTTablePhysics.surfaceY))
            XCTAssertEqual(extraction.parts.count, 6)
            original = try XCTUnwrap(extraction.replacements.first?.geometry.materials.first)
        }
        SCNTransaction.flush()
        try await Task.sleep(nanoseconds: 50_000_000)
        XCTAssertNil(original, "A geometry cache must not retain the first scene's materials")
        let model = try XCTUnwrap(TableModelLoader.loadTable())
        model.visualNode.position.y += BTTablePhysics.surfaceY - model.surfaceY
        let extraction = try PocketLeatherMesh.cachedExtraction(from: model.visualNode,
            centers: AngleSceneCalculator.pocketPositions(surfaceY: BTTablePhysics.surfaceY))
        XCTAssertEqual(extraction.parts.count, 6)
        XCTAssertTrue(extraction.parts.allSatisfy { $0.geometry.firstMaterial?.name == "Leather" })
        XCTAssertTrue(extraction.replacements.allSatisfy { !$0.geometry.materials.isEmpty })
    }
}

extension RenderQualityV62Tests {
    func testComponentPrototypesPreserveGeometryAndIsolateLiveInstances() throws {
        TableModelLoader.resetCache()
        let full = try XCTUnwrap(TableModelLoader.loadTable())
        let parts = try XCTUnwrap(TableModelLoader.loadTable(includeVisual: false))
        XCTAssertTrue(parts.visualNode.childNodes.isEmpty)
        XCTAssertEqual(Set(full.ballNodes.keys), Set(parts.ballNodes.keys))
        XCTAssertEqual(full.ballNodes.count, 16)
        XCTAssertEqual(full.appliedScale.x, parts.appliedScale.x)
        XCTAssertEqual(full.surfaceY, parts.surfaceY)
        func compare(_ a: SCNNode, _ b: SCNNode) {
            XCTAssertFalse(a === b); XCTAssertEqual(a.name, b.name)
            XCTAssertEqual(a.simdTransform, b.simdTransform)
            XCTAssertEqual(a.childNodes.count, b.childNodes.count)
            if let x = a.geometry, let y = b.geometry {
                XCTAssertFalse(x === y)
                XCTAssertEqual(x.sources.map(\.data), y.sources.map(\.data))
                XCTAssertEqual(x.elements.map(\.data), y.elements.map(\.data))
                XCTAssertEqual(x.materials.map(\.name), y.materials.map(\.name))
                for (m, n) in zip(x.materials, y.materials) { XCTAssertFalse(m === n) }
            } else { XCTAssertNil(a.geometry); XCTAssertNil(b.geometry) }
            for (x, y) in zip(a.childNodes, b.childNodes) { compare(x, y) }
        }
        for key in full.ballNodes.keys { compare(full.ballNodes[key]!, parts.ballNodes[key]!) }
        compare(try XCTUnwrap(full.cueStickNode), try XCTUnwrap(parts.cueStickNode))
        parts.ballNodes["_1"]?.position.x += 0.5
        parts.ballNodes["_1"]?.enumerateChildNodes { node, _ in node.geometry?.firstMaterial?.diffuse.contents = UIColor.magenta }
        let again = try XCTUnwrap(TableModelLoader.loadTable())
        compare(full.visualNode, again.visualNode)
        compare(full.ballNodes["_1"]!, again.ballNodes["_1"]!)
        TableModelLoader.resetCache()
        XCTAssertEqual(full.ballNodes.count, 16)
        XCTAssertFalse(full.visualNode.childNodes.isEmpty)
    }

    func testAllTableAndRoomRoundTripsPreserveRenderedState() throws {
        let scene = AngleTrainingScene(); scene.setupScene(recipe: .liveReference, roomStyle: .tournament)
        scene.hideAllBalls()
        for n in 0...15 {
            let key = n == 0 ? PositionPlayBall.cueKey : "_\(n)"
            scene.showBall(key: key, scenePosition: SCNVector3(Float(n % 4)*0.25-0.4,
                scene.surfaceY+BallPhysics.radius,Float(n/4)*0.2-0.3))
            scene.allBallNodes[key]?.simdOrientation = simd_quatf(angle: Float(n)*0.3, axis: SIMD3(0,1,0))
        }
        let poses = scene.allBallNodes.mapValues { ($0.simdTransform, $0.isHidden) }
        let rig = try XCTUnwrap(scene.cameraRig); rig.viewportSize = CGSize(width: 640, height: 420)
        scene.setCameraMode(.perspective3D, animated: false)
        XCTAssertTrue(rig.observeWholeTable(yaw: .pi/2)); rig.snapToTarget()
        let camera = scene.cameraNode.simdTransform
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = scene; renderer.pointOfView = scene.cameraNode; renderer.delegate = scene.contactOcclusion
        renderer.autoenablesDefaultLighting = false
        defer { renderer.scene = nil; renderer.pointOfView = nil; renderer.delegate = nil }
        func pixels() throws -> [UInt8] {
            for _ in 0..<3 { _ = renderer.snapshot(atTime: 0, with: rig.viewportSize, antialiasingMode: .multisampling4X) }
            let image = try XCTUnwrap(renderer.snapshot(atTime: 0, with: rig.viewportSize, antialiasingMode: .multisampling4X).cgImage)
            var bytes = [UInt8](repeating: 0, count: image.width*image.height*4)
            try bytes.withUnsafeMutableBytes { data in
                let context = try XCTUnwrap(CGContext(data: data.baseAddress, width: image.width, height: image.height,
                    bitsPerComponent: 8, bytesPerRow: image.width*4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            }
            for (key, pose) in poses {
                XCTAssertEqual(scene.allBallNodes[key]?.simdTransform, pose.0)
                XCTAssertEqual(scene.allBallNodes[key]?.isHidden, pose.1)
            }
            XCTAssertEqual(scene.cameraNode.simdTransform, camera)
            return bytes
        }
        func unchanged(_ before: [UInt8], _ after: [UInt8], _ label: String) {
            XCTAssertEqual(before.count, after.count)
            let mean = zip(before,after).reduce(0.0) { $0+abs(Double($1.0)-Double($1.1)) }/Double(before.count)
            print("Appearance round trip \(label): \(mean)")
            XCTAssertLessThan(mean,0.5,label)
        }
        // Evict the importer before the first render of these native bindings.
        // Compare against independently reopened maps, not a previously drawn
        // scene that could mask a missing native image provider.
        TableModelLoader.withNativeMaterialBacking { XCTAssertNotNil($0) }
        XCTAssertTrue(scene.applyTableStyle(.walnut))
        TableResourceCache.shared.purge()
        TableModelLoader.withNativeMaterialBacking { XCTAssertNil($0) }
        let borrowedAfterEviction = try pixels()
        XCTAssertTrue(scene.applyTableStyle(.standard))
        XCTAssertTrue(scene.applyTableStyle(.walnut))
        unchanged(borrowedAfterEviction, try pixels(), "unrendered native bindings after eviction")
        for style in TableStyle.allCases {
            XCTAssertTrue(scene.applyTableStyle(style)); let before = try pixels()
            for other in TableStyle.allCases.reversed() { XCTAssertTrue(scene.applyTableStyle(other, showsSights: false)) }
            XCTAssertTrue(scene.applyTableStyle(style, showsSights: true))
            unchanged(before,try pixels(),style.rawValue)
        }
        for style in RoomStyle.allCases {
            scene.installReferenceRoom(style: style); let before = try pixels()
            for other in RoomStyle.allCases.reversed() { scene.installReferenceRoom(style: other) }
            scene.installReferenceRoom(style: style)
            unchanged(before,try pixels(),"room-"+style.rawValue)
        }
    }
}

extension RenderQualityV62Tests {
    func testSurfaceWarmupFailurePropagatesAndDoesNotPoisonCache() throws {
        let name = "warmup-failure-\(UUID().uuidString)"
        let denied = NSError(domain: MTLCommandBufferErrorDomain,
                            code: Int(MTLCommandBufferError.notPermitted.rawValue))
        XCTAssertThrowsError(try TableSurfaceTextures.cachedTexture(name, loader: { _ in throw denied })) {
            XCTAssertEqual(($0 as NSError).domain, denied.domain)
            XCTAssertEqual(($0 as NSError).code, denied.code)
        }
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let texture = try XCTUnwrap(device.makeTexture(descriptor:
            .texture2DDescriptor(pixelFormat: .r8Unorm, width: 1, height: 1, mipmapped: false)))
        let retried = try TableSurfaceTextures.cachedTexture(name, loader: { _ in texture })
        XCTAssertTrue(retried === texture)
        let cached = try TableSurfaceTextures.cachedTexture(name, loader: { _ in
            XCTFail("Successful retry must be cached")
            throw denied
        })
        XCTAssertTrue(cached === texture)
        TableSurfaceTextures.resetCache()
    }

    func testBackgroundInitialWarmupDefersUntilActiveAndResignCancels() async throws {
        let cache = TableResourceCache(retainsForegroundHotSet: true, initialApplicationState: .background)
        defer { cache.purge() }
        cache.warmForEntry()
        XCTAssertFalse(cache.warming)
        XCTAssertFalse(cache.warmed)
        NotificationCenter.default.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        XCTAssertTrue(cache.warming, "Deferred startup must resume when active")
        NotificationCenter.default.post(name: UIApplication.willResignActiveNotification, object: nil)
        XCTAssertFalse(cache.warming, "Drain before didEnterBackground, not after GPU permission is lost")
        cache.warmForEntry()
        XCTAssertFalse(cache.warming, "Inactive entry must not enqueue another GPU load")
        NotificationCenter.default.post(name: UIApplication.didEnterBackgroundNotification, object: nil)
        XCTAssertFalse(cache.warmed)
        NotificationCenter.default.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        let deadline = Date().addingTimeInterval(20)
        while !cache.warmed, Date() < deadline {
            try await Task.sleep(nanoseconds: 50_000_000)
        }
        XCTAssertTrue(cache.warmed, "Foreground retry must complete actual texture preparation")
        XCTAssertFalse(cache.warming)
        XCTAssertEqual(TableSurfaceTextures.woodRoughness.pixelFormat, .r8Unorm)
    }

    func testSingleChannelSurfaceMapsPreserveEveryMipByte() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        for name in ["WoodCoat_Wood", "LeatherMicro_roughness"] {
            let url = try XCTUnwrap(Bundle.main.url(forResource: name, withExtension: "png"))
            let source = try MTKTextureLoader(device: device).newTexture(URL: url, options: [
                .SRGB: false, .generateMipmaps: true, .origin: MTKTextureLoader.Origin.bottomLeft,
                .textureStorageMode: MTLStorageMode.shared.rawValue])
            let compact = name == "WoodCoat_Wood" ? TableSurfaceTextures.woodRoughness : TableSurfaceTextures.leatherRoughness
            XCTAssertEqual(compact.pixelFormat, .r8Unorm)
            XCTAssertEqual(compact.width, source.width); XCTAssertEqual(compact.height, source.height)
            XCTAssertEqual(compact.mipmapLevelCount, source.mipmapLevelCount)
            let red = source.pixelFormat == .bgra8Unorm ? 2 : 0
            XCTAssertTrue(source.pixelFormat == .bgra8Unorm || source.pixelFormat == .rgba8Unorm)
            var bytes = 0
            for level in 0..<source.mipmapLevelCount {
                let width = max(1, source.width >> level), height = max(1, source.height >> level)
                var rgba = [UInt8](repeating: 0, count: width*height*4)
                var actual = [UInt8](repeating: 0, count: width*height)
                rgba.withUnsafeMutableBytes { source.getBytes($0.baseAddress!, bytesPerRow: width*4, from: MTLRegionMake2D(0,0,width,height), mipmapLevel: level) }
                actual.withUnsafeMutableBytes { compact.getBytes($0.baseAddress!, bytesPerRow: width, from: MTLRegionMake2D(0,0,width,height), mipmapLevel: level) }
                let expected = stride(from: red, to: rgba.count, by: 4).map { rgba[$0] }
                XCTAssertEqual(actual, expected, "\(name) mip \(level)")
                bytes += actual.count
            }
            print("R8 exact mips \(name): rgbaBytes=\(bytes*4) r8Bytes=\(bytes)")
        }
        XCTAssertNotEqual(TableSurfaceTextures.leatherNormal.pixelFormat, .r8Unorm)
        let borrowed = TableSurfaceTextures.woodRoughness
        XCTAssertTrue(borrowed === TableSurfaceTextures.woodRoughness)
        TableSurfaceTextures.resetCache()
        XCTAssertFalse(borrowed === TableSurfaceTextures.woodRoughness)
        XCTAssertEqual(borrowed.width,1024)
    }

    func testRoomStylesShareOnlyImmutableYarnAndPurgePreservesBorrower() throws {
        BakedTrainingRoom.resetCache(); MobileReferenceLighting.resetImageCache()
        func yarn(_ room: SCNNode) throws -> UIImage {
            let floor = try XCTUnwrap(room.childNode(withName: "room_floor", recursively: true))
            var result: UIImage?
            floor.enumerateChildNodes { node,_ in
                if let image = node.geometry?.firstMaterial?.multiply.contents as? UIImage { result = image }
            }
            return try XCTUnwrap(result)
        }
        let first = BakedTrainingRoom.make(style:.tournament)
        let a = try yarn(first)
        for style in RoomStyle.allCases {
            let room = BakedTrainingRoom.make(style:style)
            XCTAssertTrue(a === (try yarn(room)))
        }
        let expected = try XCTUnwrap(a.pngData())
        MobileReferenceLighting.resetImageCache(); BakedTrainingRoom.resetCache()
        let second = BakedTrainingRoom.make(style:.eastern)
        XCTAssertFalse(a === (try yarn(second)))
        XCTAssertEqual(try XCTUnwrap(yarn(second).pngData()),expected)
        XCTAssertEqual(try XCTUnwrap(yarn(first).pngData()),expected)
    }

    func testModelAndFallbackRecipesKeepOnlyReopenableTextureReferences() async throws {
        TableResourceCache.shared.purge()
        autoreleasepool { _ = TableModelLoader.loadTable(); _ = TableModelLoader.loadTable() }
        weak var source: SCNMaterial?
        var recipe: TableMaterialRecipe!
        try autoreleasepool {
            let model = try XCTUnwrap(TableModelLoader.loadTable())
            let other = try XCTUnwrap(TableModelLoader.loadTable())
            func wood(_ node: SCNNode) throws -> SCNMaterial {
                var result: SCNMaterial?
                node.enumerateChildNodes { child, _ in
                    if let material = child.geometry?.materials.first(where: { $0.name == "Wood" }) { result = material }
                }
                return try XCTUnwrap(result)
            }
            let original = try wood(model.visualNode)
            let originalURL = try XCTUnwrap(original.diffuse.contents as? URL)
            source = original
            XCTAssertEqual(originalURL, try wood(other.visualNode).diffuse.contents as? URL)
            recipe = TableMaterialRecipe(original)
            let file = try XCTUnwrap(recipe.make().diffuse.contents as? URL)
            let archive = try XCTUnwrap(TableMaterialRecipe.sourceContents(file) as? URL)
            let query = try XCTUnwrap(URLComponents(url: archive, resolvingAgainstBaseURL: false)?.queryItems)
            let offset = try XCTUnwrap(UInt64(try XCTUnwrap(query.first { $0.name == "offset" }?.value)))
            let size = try XCTUnwrap(Int(try XCTUnwrap(query.first { $0.name == "size" }?.value)))
            let handle = try FileHandle(forReadingFrom: URL(fileURLWithPath: archive.path))
            defer { try? handle.close() }
            try handle.seek(toOffset: offset)
            XCTAssertEqual(try Data(contentsOf: file), try handle.read(upToCount: size))
            recipe = TableMaterialRecipe(original)
        }
        SCNTransaction.flush(); try await Task.sleep(nanoseconds:50_000_000)
        XCTAssertNil(source, "Neither the model prototype nor a fallback recipe may own the native material")
        let restored = recipe.make()
        let file = try XCTUnwrap(restored.diffuse.contents as? URL)
        XCTAssertEqual(UIImage(contentsOfFile: file.path)?.cgImage?.width, 2048)
        XCTAssertNotNil(TableMaterialRecipe.sourceContents(file) as? URL)
        TableResourceCache.shared.purge()
        XCTAssertEqual(UIImage(contentsOfFile: file.path)?.cgImage?.width, 2048, "Purging owners must preserve a borrower's lazy file")
    }
}
