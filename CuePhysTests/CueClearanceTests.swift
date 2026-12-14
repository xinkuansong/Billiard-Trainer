//
//  CueClearanceTests.swift
//  CuePhysTests
//
//  Geometry / clearance unit tests for cue elevation, collision guard,
//  follow-through clamp. Evidence drafts: build/cue-clearance-evidence/
//
//  Run:
//    xcodebuild test -scheme CuePhys \
//      -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
//      -only-testing:CuePhysTests/CueClearanceTests
//

import XCTest
import SceneKit
import SwiftUI
@testable import CuePhys

final class CueClearanceTests: XCTestCase {

    private let r = AngleSceneCalculator.ballRadius
    private let y: Float = 0.8286  // tableSurfaceY + R

    // MARK: - A. Elevation / occlusion

    /// Rear ball clearance must hold on the shaft surface throughout the stroke.
    func test_elevation_ballSixCmBehind() {
        let cue = SCNVector3(0, y, 0)
        let aim = SCNVector3(1, 0, 0)  // back = −X
        let obstacle = SCNVector3(-0.06, y, 0)
        let result = CueStick.requiredElevation(
            cueBallPosition: cue, aimDirection: aim, obstacleCenters: [obstacle]
        )
        guard case .angle(let elev) = result else {
            return XCTFail("expected angle, got blocked")
        }
        assertClearsBall(pivot: cue, aim: aim, elevation: elev, obstacle: obstacle)
        XCTAssertGreaterThan(elev, CueStick.minElevationRadians)
        XCTAssertLessThan(elev, CueStick.maxElevationRadians)
    }

    /// Lateral 10 cm at s=6 cm → no ball occlusion → cushion/min baseline.
    func test_elevation_farLateralNoOcclusion() {
        let cue = SCNVector3(0, y, 0)
        let aim = SCNVector3(1, 0, 0)
        let obstacle = SCNVector3(-0.06, y, 0.10)
        let withBall = CueStick.requiredElevation(
            cueBallPosition: cue, aimDirection: aim, obstacleCenters: [obstacle]
        )
        let baseline = CueStick.requiredElevation(
            cueBallPosition: cue, aimDirection: aim, obstacleCenters: []
        )
        XCTAssertEqual(withBall, baseline, "far lateral must not raise elevation")
    }

    /// A centre strike with a touching ball behind still fits below the 60° cap.
    func test_elevation_legalTouchingBehind_belowSixty() {
        let cue = SCNVector3(0, y, 0)
        let aim = SCNVector3(1, 0, 0)
        let obstacle = SCNVector3(-2 * r, y, 0)  // legal touching behind
        let result = CueStick.requiredElevation(
            cueBallPosition: cue, aimDirection: aim, obstacleCenters: [obstacle]
        )
        guard case .angle(let elev) = result else {
            return XCTFail("legal touching-behind must not block; got \(result)")
        }
        assertClearsBall(pivot: cue, aim: aim, elevation: elev, obstacle: obstacle)
        XCTAssertLessThan(elev, CueStick.maxElevationRadians)
    }

    /// Synthetic overlapping centres (s=0.02 < 2R) → elev > 60° → `.blocked`.
    ///
    /// **Not a legal layout**: centre distance 2 cm ≪ 2R = 5.715 cm (balls would interpenetrate).
    /// This case exercises the defensive branch without a legal-layout assumption.
    func test_elevation_closeObstacleBlocked() {
        let cue = SCNVector3(0, y, 0)
        let aim = SCNVector3(1, 0, 0)
        let obstacle = SCNVector3(-0.02, y, 0)
        let result = CueStick.requiredElevation(
            cueBallPosition: cue, aimDirection: aim, obstacleCenters: [obstacle]
        )
        XCTAssertEqual(result, .blocked)
    }

    private func assertClearsBall(pivot: SCNVector3, aim: SCNVector3, elevation: Float,
                                  obstacle: SCNVector3, file: StaticString = #filePath, line: UInt = #line) {
        for pull in [CueStroke.followThroughPull, Float(0), 0.15, 0.4] {
            // Use the most-forward allowed inset, independently sample the rendered shaft.
            let segment = CueClearance.shaftSegment(strikePosition: pivot, aimDirection: aim,
                elevation: elevation, pullBack: pull - r)
            for i in 0...200 {
                let u = Float(i) / 200
                let p = SCNVector3(segment.tip.x + (segment.butt.x-segment.tip.x)*u,
                                   segment.tip.y + (segment.butt.y-segment.tip.y)*u,
                                   segment.tip.z + (segment.butt.z-segment.tip.z)*u)
                let distance = sqrtf(powf(p.x-obstacle.x,2)+powf(p.y-obstacle.y,2)+powf(p.z-obstacle.z,2))
                XCTAssertGreaterThanOrEqual(distance, r + CueClearance.shaftRadius(alongShaftU:u), file:file,line:line)
            }
        }
    }

    func testLowStrikeRaisesCueAndClearsRearBallThroughoutStroke() throws {
        let aim = SCNVector3(1,0,0), obstacle = SCNVector3(-2*r,y,0)
        var previous: Float = 0
        for spin in [0.5, 0, -0.5] {
            let pivot = CueStroke.strikePosition(cue:SCNVector3(0,y,0),aim:aim,spinX:0,spinY:spin)
            let angle = try XCTUnwrap(CueStick.requiredElevation(cueBallPosition:pivot,
                aimDirection:aim,obstacleCenters:[obstacle]).radians)
            XCTAssertGreaterThan(angle,previous)
            assertClearsBall(pivot:pivot,aim:aim,elevation:angle,obstacle:obstacle)
            previous=angle
        }
    }

    func testNearRailSpinAndObliqueStrokeMatrix() throws {
        var minimumGap = Float.infinity
        var cases = 0
        for side in 0..<4 {
            for distance: Float in [r,0.03,0.05,0.1] {
                for spin in [-0.5,0,0.5] {
                    for degrees: Float in [-80,-45,0,45,80] {
                        let a=degrees * .pi/180
                        let aim: SCNVector3
                        let cue: SCNVector3
                        switch side {
                        case 0: cue=SCNVector3(-1.27+distance,y,0.2); aim=SCNVector3(cosf(a),0,sinf(a))
                        case 1: cue=SCNVector3(1.27-distance,y,0.2); aim=SCNVector3(-cosf(a),0,sinf(a))
                        case 2: cue=SCNVector3(0.3,y,-0.635+distance); aim=SCNVector3(sinf(a),0,cosf(a))
                        default: cue=SCNVector3(0.3,y,0.635-distance); aim=SCNVector3(sinf(a),0,-cosf(a))
                        }
                        let pivot=CueStroke.strikePosition(cue:cue,aim:aim,spinX:0,spinY:spin)
                        let elevation=try XCTUnwrap(CueStick.requiredElevation(cueBallPosition:pivot,aimDirection:aim).radians)
                        let inset=CueStroke.tipInset(spinX:0,spinY:spin)
                        for pull in [CueStroke.followThroughPull,Float(0),0.15,0.4] {
                            let segment=CueClearance.shaftSegment(strikePosition:pivot,aimDirection:aim,
                                elevation:elevation,pullBack:pull-inset)
                            for i in 0...200 {
                                let u=Float(i)/200
                                let p=SCNVector3(segment.tip.x+(segment.butt.x-segment.tip.x)*u,
                                    segment.tip.y+(segment.butt.y-segment.tip.y)*u,
                                    segment.tip.z+(segment.butt.z-segment.tip.z)*u)
                                let radius=CueClearance.shaftRadius(alongShaftU:u)+0.001
                                // Euclidean distance to each closed rail solid, not the solver's angle formula.
                                for gap in [1.27-p.x,1.27+p.x,0.635-p.z,0.635+p.z] as [Float] {
                                    let d=hypotf(max(0,gap),max(0,p.y-(0.8+0.038)))-radius
                                    minimumGap=min(minimumGap,d)
                                }
                            }
                        }
                        cases += 1
                    }
                }
            }
        }
        XCTAssertGreaterThanOrEqual(minimumGap,0)
        print("[CueRailMatrix] cases=\(cases), minimum surface gap=\(minimumGap*1000) mm")
    }

    func testRailHeightTranslationAndSubFiveCentimetreResponse() throws {
        let aim=SCNVector3(1,0,0)
        func angle(_ distance: Float,_ surface: Float) throws -> Float {
            try XCTUnwrap(CueStick.requiredElevation(
                cueBallPosition:SCNVector3(-1.27+distance,surface+r*0.5,0),
                aimDirection:aim,surfaceY:surface).radians)
        }
        XCTAssertGreaterThan(try angle(0.03,0.8),try angle(0.05,0.8))
        XCTAssertEqual(try angle(0.03,0.8),try angle(0.03,1.2),accuracy:1e-5)
    }

    func testElevatedFollowThroughStopsAboveCloth() throws {
        let aim=SCNVector3(1,0,0)
        for spin in [-0.5,0,0.5] {
            for angle: Float in [0.05,0.4,0.8,1.0471976] {
                let strike=CueStroke.strikePosition(cue:SCNVector3(0,y,0),aim:aim,spinX:0,spinY:spin)
                let inset=CueStroke.tipInset(spinX:0,spinY:spin)
                let end=CueStroke.clampedFollowThroughPull(cueBallPosition:strike,aimDirection:aim,
                    obstacleCenters:[],elevation:angle,tipInset:inset,surfaceY:0.8)
                XCTAssertGreaterThanOrEqual(end,CueStroke.followThroughPull)
                XCTAssertLessThanOrEqual(end,0)
                for i in 0...100 {
                    let pull=CueStroke.followThrough(at:Double(i)/100*CueStroke.followThroughDuration,endPull:end)
                    let segment=CueClearance.shaftSegment(strikePosition:strike,aimDirection:aim,
                        elevation:angle,pullBack:pull-inset)
                    XCTAssertGreaterThan(segment.tip.y-CueClearance.tipRadius,0.8)
                }
            }
        }
    }

    @MainActor
    func testLoadedCueNearRailGeometryAndSnapshots() throws {
        let scene=AngleTrainingScene()
        scene.configureDailyClearanceRendering()
        scene.setupScene()
        scene.setCameraMode(.perspective3D,animated:false)
        scene.hideAllBalls()
        let camera=SCNNode(); camera.camera=SCNCamera()
        camera.camera?.fieldOfView=36; camera.camera?.zNear=0.001
        scene.rootNode.addChildNode(camera)
        let renderer=SCNRenderer(device:nil,options:nil)
        renderer.scene=scene;renderer.pointOfView=camera
        let aim=SCNVector3(1,0,0)
        var minimumGap=Float.infinity
        for distance: Float in [0.03,0.05] {
            let cue=SCNVector3(-1.27+distance,scene.surfaceY+r,0.2)
            scene.showBall(key:PositionPlayBall.cueKey,scenePosition:cue)
            let strike=CueStroke.strikePosition(cue:cue,aim:aim,spinX:0,spinY:-0.5)
            let elevation=try XCTUnwrap(CueStick.requiredElevation(cueBallPosition:strike,
                aimDirection:aim,surfaceY:scene.surfaceY).radians)
            let endPull=CueStroke.clampedFollowThroughPull(cueBallPosition:strike,aimDirection:aim,
                obstacleCenters:[],elevation:elevation,tipInset:scene.cueTipInset(forStrike:strike) ?? 0,
                surfaceY:scene.surfaceY)
            for pull: Float in [0,0.15,endPull] {
                scene.updateCueStick(cueBallPosition:strike,aimDirection:aim,pullBack:pull,elevationOverride:elevation)
                let stick=try XCTUnwrap(scene.cueStick)
                XCTAssertFalse(stick.rootNode.isHidden)
                var vertices=0
                stick.rootNode.enumerateHierarchy { node,_ in
                    for source in node.geometry?.sources(for:.vertex) ?? [] {
                        guard source.usesFloatComponents,source.bytesPerComponent==4 else { continue }
                        source.data.withUnsafeBytes { bytes in
                            for i in 0..<source.vectorCount {
                                let offset=source.dataOffset+i*source.dataStride
                                let point=SCNVector3(bytes.loadUnaligned(fromByteOffset:offset,as:Float.self),
                                    bytes.loadUnaligned(fromByteOffset:offset+4,as:Float.self),
                                    bytes.loadUnaligned(fromByteOffset:offset+8,as:Float.self))
                                let p=node.convertPosition(point,to:scene.rootNode)
                                if p.x <= -1.27 { minimumGap=min(minimumGap,p.y-(scene.surfaceY+0.038)) }
                                XCTAssertGreaterThan(p.y,scene.surfaceY,"Loaded cue must not enter cloth")
                                vertices += 1
                            }
                        }
                    }
                }
                XCTAssertGreaterThan(vertices,100,"Must check the bundled cue mesh")
                camera.position=SCNVector3(-1.17,scene.surfaceY+0.24,0.73)
                camera.look(at:SCNVector3(-1.30,scene.surfaceY+0.12,0.2),
                            up:SCNVector3(0,1,0),localFront:SCNVector3(0,0,-1))
                SCNTransaction.flush()
                let image=renderer.snapshot(atTime:0,with:CGSize(width:900,height:700),antialiasingMode:.multisampling4X)
                let attachment=XCTAttachment(image:image)
                attachment.name="low-rail-\(Int(distance*1000))mm-pull-\(Int(pull*1000))mm"
                attachment.lifetime = .keepAlways
                add(attachment)
            }
        }
        XCTAssertGreaterThan(minimumGap,0)
        print("[LoadedCueRail] minimum vertex gap=\(minimumGap*1000) mm")
    }

    func testStrikeAccessDependsOnDirectionAndRestrictsLowPoints() throws {
        let near=CueStrikeAccess(cue:SCNVector3(-1.21,0.8+r,0.2),aim:SCNVector3(1,0,0),obstacles:[],surfaceY:0.8)
        XCTAssertFalse(near.isAvailable(spinX:0,spinY:-0.5))
        XCTAssertTrue(near.isAvailable(spinX:0,spinY:0.5))
        let along=CueStrikeAccess(cue:near.cue,aim:SCNVector3(0,0,1),obstacles:[],surfaceY:0.8)
        XCTAssertTrue(along.isAvailable(spinX:0,spinY:-0.5),"Near a rail alone is not a ban")
        let far=CueStrikeAccess(cue:SCNVector3(0,0.8+r,0),aim:near.aim,obstacles:[],surfaceY:0.8)
        XCTAssertTrue(far.isAvailable(spinX:0,spinY:-0.5))
        XCTAssertFalse(near.isAvailable(spinX:0,spinY:0.6))
        let tight=CueStrikeAccess(cue:SCNVector3(-1.24,0.8+r,0.2),aim:near.aim,obstacles:[],surfaceY:0.8)
        XCTAssertFalse(tight.isAvailable(spinX:0,spinY:-0.5),"Frozen low spin remains unavailable")
        let high=try XCTUnwrap(tight.constrained(spinX:0,spinY:-0.5))
        XCTAssertGreaterThan(high.y,-0.5,"Frozen low spin must be corrected to a reachable contact")
        XCTAssertTrue(tight.isAvailable(spinX:high.x,spinY:high.y))
        let blocked=CueStrikeAccess(cue:far.cue,aim:far.aim,
            obstacles:[SCNVector3(-0.07,far.cue.y,0)],surfaceY:0.8)
        XCTAssertFalse(blocked.isAvailable(spinX:0,spinY:-0.5),"A ball behind the cue also limits low spin")
        let constrained=try XCTUnwrap(near.constrained(spinX:0,spinY:-0.5))
        XCTAssertTrue(near.isAvailable(spinX:constrained.x,spinY:constrained.y))
        XCTAssertGreaterThan(constrained.y,-0.5)
        XCTAssertNil(near.resolvedPose(spinX:0,spinY:-0.5))
    }

    func testThirtyDegreeAccessAndAutomaticProjection() throws {
        let room=CueStrikeAccess(cue:SCNVector3(-1.17,0.8+r,0.2),aim:SCNVector3(1,0,0),obstacles:[],surfaceY:0.8)
        let low=try XCTUnwrap(room.resolvedPose(spinX:0,spinY:-0.5))
        XCTAssertGreaterThan(low.elevation,15 * .pi/180)
        XCTAssertLessThan(low.elevation,30 * .pi/180)
        XCTAssertEqual(room.constrained(spinX:0,spinY:-0.5)?.y,-0.5)
        let near=CueStrikeAccess(cue:SCNVector3(-1.225,0.8+r,0.2),aim:room.aim,obstacles:[],surfaceY:0.8)
        XCTAssertTrue(near.isAvailable(spinX:0,spinY:0),"Do not reject a reachable raised-cue centre contact")
        XCTAssertFalse(near.isAvailable(spinX:0,spinY:-0.5))
        let automatic=try XCTUnwrap(near.constrained(spinX:0,spinY:-0.5))
        XCTAssertTrue(near.isAvailable(spinX:automatic.x,spinY:automatic.y))
        XCTAssertGreaterThan(automatic.y,-0.5)
        let tightSide=CueStrikeAccess(cue:SCNVector3(0,0.8+r,0),aim:room.aim,
            obstacles:[SCNVector3(-0.03,0.8+r,-sqrtf(4*r*r-0.03*0.03))],surfaceY:0.8)
        XCTAssertFalse(tightSide.isAvailable(spinX:0.5,spinY:0))
        let side=try XCTUnwrap(tightSide.constrained(spinX:0.5,spinY:0))
        XCTAssertTrue(tightSide.isAvailable(spinX:side.x,spinY:side.y))
        XCTAssertLessThan(abs(side.x),0.5)
        XCTAssertEqual(near.constrained(spinX:automatic.x,spinY:automatic.y)?.y,automatic.y)
        // Lateral separation is real clearance, not a head-on obstacle.
        let lateral=CueStrikeAccess(cue:SCNVector3(0,0.8+r,0),aim:room.aim,
            obstacles:[SCNVector3(-0.07,0.8+r,0.043)],surfaceY:0.8)
        XCTAssertTrue(lateral.isAvailable(spinX:0,spinY:0))
    }

    func testAutomaticDefaultBalancesElevationWithoutChangingValidSelection() throws {
        let access=CueStrikeAccess(cue:SCNVector3(-1.225,0.8+r,0.2),aim:SCNVector3(1,0,0),obstacles:[],surfaceY:0.8)
        let nearest=try XCTUnwrap(access.constrained(spinX:0,spinY:-0.5))
        let chosen=try XCTUnwrap(access.automaticPoint(spinX:0,spinY:-0.5))
        let boundary=try XCTUnwrap(access.resolvedPose(spinX:nearest.x,spinY:nearest.y))
        let preferred=try XCTUnwrap(access.resolvedPose(spinX:chosen.x,spinY:chosen.y))
        XCTAssertLessThan(preferred.elevation,boundary.elevation-0.01)
        XCTAssertEqual(access.automaticPoint(spinX:chosen.x,spinY:chosen.y)?.y,chosen.y)
        XCTAssertEqual(access.automaticPoint(spinX:0,spinY:0.5)?.y,0.5)
    }

    @MainActor
    func testAutomaticCorrectionUpdatesPredictionAndCue() async throws {
        let vm=PositionPlayViewModel();vm.setupScene()
        vm.loadBoard(BoardSnapshot(onTable:[PositionPlayBall.cueKey:CanvasPoint(x:0.06/2.54,y:0.25),
            "_1":CanvasPoint(x:0.6,y:0.25)]))
        vm.spinY = -0.5
        for _ in 0..<200 {
            if !vm.isComputing, vm.solvedShot != nil, vm.spinY > -0.5 { break }
            try await Task.sleep(nanoseconds:50_000_000)
        }
        let solved=try XCTUnwrap(vm.solvedShot)
        XCTAssertGreaterThan(vm.spinY,-0.5)
        XCTAssertEqual(solved.shot.spinX,vm.spinX,accuracy:1e-8)
        XCTAssertEqual(solved.shot.spinY,vm.spinY,accuracy:1e-8)
        XCTAssertFalse(try XCTUnwrap(vm.scene.cueStick).rootNode.isHidden)
        let access=try XCTUnwrap(vm.scene.cueAccessSnapshot)
        XCTAssertTrue(access.isAvailable(spinX:vm.spinX,spinY:vm.spinY))
    }

    func testAccessiblePoseKeepsSelectedContactAndClearsRails() throws {
        var count=0
        for distance: Float in [0.03,0.05,0.1,0.2,0.4] {
            let context=CueStrikeAccess(cue:SCNVector3(-1.27+distance,0.8+r,0.2),
                aim:SCNVector3(1,0,0),obstacles:[],surfaceY:0.8)
            for x in stride(from:-0.4,through:0.4,by:0.1) {
                for y in stride(from:-0.4,through:0.4,by:0.1) {
                    guard let pose=context.resolvedPose(spinX:x,spinY:y) else { continue }
                    XCTAssertLessThanOrEqual(pose.elevation,CueStrikeAccess.maximumElevation)
                    let stick=CueStick()
                    stick.update(cueBallPosition:pose.pivot,aimDirection:context.aim,
                        elevation:pose.elevation,tipInset:pose.inset)
                    let tip=stick.rootNode.convertPosition(SCNVector3(0,0,CueClearance.tipOffset-pose.inset),to:nil)
                    let back=SCNVector3(-cosf(pose.elevation),sinf(pose.elevation),0)
                    let n=SCNVector3((pose.contact.x-context.cue.x)/r,(pose.contact.y-context.cue.y)/r,(pose.contact.z-context.cue.z)/r)
                    let rho=CuePhysics.tipCurvatureRadius
                    XCTAssertEqual(tip.y,pose.contact.y+rho*(n.y-back.y)+0.0001*back.y,accuracy:1e-6)
                    XCTAssertEqual(tip.z,pose.contact.z+rho*n.z,accuracy:1e-6)
                    let contact=pose.contact
                    XCTAssertEqual(sqrtf(powf(contact.x-context.cue.x,2)+powf(contact.y-context.cue.y,2)+powf(contact.z-context.cue.z,2)),r,accuracy:1e-6)
                    for i in 0...300 {
                        let t=Float(i)/300*CueClearance.shaftLength
                        let point=stick.rootNode.convertPosition(SCNVector3(0,0,CueClearance.tipOffset-pose.inset+t),to:nil)
                        let gap=hypotf(max(0,point.x+1.27),max(0,point.y-(context.surfaceY+BTTablePhysics.cushionHeight)))
                        XCTAssertGreaterThan(gap,CueClearance.shaftRadius(alongShaftU:Float(i)/300))
                    }
                    count += 1
                }
            }
        }
        XCTAssertGreaterThan(count,50)
        print("[CueAccess] verified accessible poses=\(count)")
    }

    @MainActor
    func testAimAndStrokeKeepSameAccessibleContact() throws {
        let scene=AngleTrainingScene();scene.setupScene();scene.hideAllBalls()
        let cue=SCNVector3(-1.07,scene.surfaceY+r,0.2),aim=SCNVector3(1,0,0)
        scene.showBall(key:PositionPlayBall.cueKey,scenePosition:cue)
        let strike=CueStroke.strikePosition(cue:cue,aim:aim,spinX:0.2,spinY:-0.2)
        scene.updateCueStick(cueBallPosition:strike,aimDirection:aim)
        let stick=try XCTUnwrap(scene.cueStick)
        XCTAssertFalse(stick.rootNode.isHidden)
        let address=stick.rootNode.position,rotation=stick.rootNode.eulerAngles
        scene.runCueStroke(strikePosition:strike,aim:aim,velocity:1.5,onContact:{})
        XCTAssertEqual(stick.rootNode.position.x,address.x,accuracy:1e-6)
        XCTAssertEqual(stick.rootNode.position.y,address.y,accuracy:1e-6)
        XCTAssertEqual(stick.rootNode.eulerAngles.x,rotation.x,accuracy:1e-6)
        scene.hideCueStick()
        XCTAssertNil(scene.cueAccessSnapshot)
    }

    @MainActor
    func testMinimumElevationForHighRailContacts() throws {
        let scene=AngleTrainingScene();scene.setupScene();scene.hideAllBalls()
        let stick=try XCTUnwrap(scene.cueStick)
        print("[CueMinimum] profile first=\(stick.clearanceProfile.prefix(4)) last=\(stick.clearanceProfile.suffix(1))")
        for end: Float in [0.01,0.03,0.1,0.5,1.5] {
            print("[CueMinimum] radius before \(end)=\(stick.clearanceProfile.filter{$0.start<end}.map(\.radius).max() ?? 0)")
        }
        for gap: Float in [0,0.005,0.01,0.02,0.04] {
            let cue=SCNVector3(-1.27+r+gap,scene.surfaceY+r,0.2)
            scene.showBall(key:PositionPlayBall.cueKey,scenePosition:cue)
            let access=try XCTUnwrap(scene.cueStrikeAccess(aim:SCNVector3(1,0,0)))
            for spin: Double in [0,0.25,0.5] {
                let solved=access.resolvedPose(spinX:0,spinY:spin)
                if spin == 0.5 { XCTAssertNotNil(solved,"Highest contact must remain feasible at these rail gaps") }
                guard let pose=solved else {
                    print("[CueMinimum] gap=\(gap) spin=\(spin) blocked");continue
                }
                print("[CueMinimum] gap=\(gap) spin=\(spin) degrees=\(pose.elevation*180 / .pi)")
                XCTAssertTrue(access.clears(pose))
                if spin == 0.5 && gap >= 0.005 { XCTAssertLessThan(pose.elevation,8 * .pi/180) }
                // Independent lower-angle sweep catches an earlier feasible region.
                for degrees in stride(from:3.0,to:Double(pose.elevation*180 / .pi)-0.01,by:0.5) {
                    XCTAssertFalse(access.clears(access.pose(spinX:0,spinY:spin,elevation:Float(degrees) * .pi/180)))
                }
                if pose.elevation > CueStick.minElevationRadians+0.0001 {
                    XCTAssertFalse(access.clears(access.pose(spinX:0,spinY:spin,elevation:pose.elevation-0.0001)))
                }
                if spin == 0.5 {
                    scene.updateCueStick(cueBallPosition:CueStroke.strikePosition(cue:cue,aim:access.aim,spinX:0,spinY:spin),aimDirection:access.aim)
                    let camera=SCNNode();camera.camera=SCNCamera();camera.camera?.fieldOfView=38;camera.camera?.zNear=0.001
                    scene.rootNode.addChildNode(camera)
                    camera.position=SCNVector3(-1.45,scene.surfaceY+0.22,0.95)
                    camera.look(at:SCNVector3(-1.4,scene.surfaceY+0.10,0.2),up:SCNVector3(0,1,0),localFront:SCNVector3(0,0,-1))
                    let renderer=SCNRenderer(device:nil,options:nil);renderer.scene=scene;renderer.pointOfView=camera
                    SCNTransaction.flush()
                    let shot=renderer.snapshot(atTime:0,with:CGSize(width:1000,height:700),antialiasingMode:.multisampling4X)
                    let attachment=XCTAttachment(image:shot);attachment.name="high-rail-gap-\(Int(gap*1000))mm"
                    attachment.lifetime = .keepAlways;add(attachment)
                    if gap >= 0.005 {
                        // Retained r2 contact envelope, same ball/contact/camera.
                        var lo=CueStick.minElevationRadians,hi=CueStrikeAccess.maximumElevation
                        for _ in 0..<20 {
                            let mid=(lo+hi)/2, old=access.pose(spinX:0,spinY:spin,elevation:(lo+hi)/2)
                            if CueStick.clearsAtElevation(strike:old.pivot,aim:access.aim,obstacles:[],surfaceY:scene.surfaceY,elevation:mid) { hi=mid } else { lo=mid }
                        }
                        let old=access.pose(spinX:0,spinY:spin,elevation:hi)
                        stick.update(cueBallPosition:old.pivot,aimDirection:access.aim,elevation:hi,tipInset:old.inset)
                        SCNTransaction.flush()
                        let before=renderer.snapshot(atTime:0,with:CGSize(width:1000,height:700),antialiasingMode:.multisampling4X)
                        let ref=XCTAttachment(image:before);ref.name="before-high-rail-gap-\(Int(gap*1000))mm"
                        ref.lifetime = .keepAlways;add(ref)
                    }
                    camera.removeFromParentNode()
                }
            }
        }
    }

    @MainActor
    func testThirtyDegreeLoadedMeshAcrossStroke() throws {
        let scene=AngleTrainingScene();scene.setupScene();scene.hideAllBalls()
        var tested=0, minimumGap=Float.infinity
        for distance: Float in [r,r+0.005,r+0.01,0.06,0.075,0.1,0.15] {
            let cue=SCNVector3(-1.27+distance,scene.surfaceY+r,0.2),aim=SCNVector3(1,0,0)
            scene.showBall(key:PositionPlayBall.cueKey,scenePosition:cue)
            let access=try XCTUnwrap(scene.cueStrikeAccess(aim:aim))
            for requestedY: Double in [-0.5,0,0.5] {
                guard let selected=access.constrained(spinX:0,spinY:requestedY) else { continue }
                let pose=try XCTUnwrap(access.resolvedPose(spinX:selected.x,spinY:selected.y))
                let stick=try XCTUnwrap(scene.cueStick)
                let end=CueStroke.clampedFollowThroughPull(cueBallPosition:pose.pivot,aimDirection:aim,
                    obstacleCenters:[],elevation:pose.elevation,tipInset:pose.inset,surfaceY:scene.surfaceY)
                for pull: Float in [0,0.15,0.4,end/2,end] {
                    stick.update(cueBallPosition:pose.pivot,aimDirection:aim,pullBack:pull,
                        elevation:pose.elevation,tipInset:pose.inset)
                    stick.rootNode.enumerateHierarchy { node,_ in
                        for source in node.geometry?.sources(for:.vertex) ?? [] {
                            guard source.usesFloatComponents,source.bytesPerComponent==4 else { continue }
                            source.data.withUnsafeBytes { bytes in
                                for i in 0..<source.vectorCount {
                                    let offset=source.dataOffset+i*source.dataStride
                                    let local=SCNVector3(bytes.loadUnaligned(fromByteOffset:offset,as:Float.self),
                                        bytes.loadUnaligned(fromByteOffset:offset+4,as:Float.self),
                                        bytes.loadUnaligned(fromByteOffset:offset+8,as:Float.self))
                                    let world=node.convertPosition(local,to:scene.rootNode)
                                    if world.x <= -1.27 {
                                        minimumGap=min(minimumGap,world.y-scene.surfaceY-BTTablePhysics.cushionHeight)
                                        XCTAssertGreaterThan(world.y,scene.surfaceY+BTTablePhysics.cushionHeight)
                                    }
                                    XCTAssertGreaterThan(world.y,scene.surfaceY)
                                    tested += 1
                                }
                            }
                        }
                    }
                }
            }
        }
        XCTAssertGreaterThan(tested,1000)
        XCTAssertGreaterThanOrEqual(minimumGap,CueStrikeAccess.railSurfaceGap-0.00001)
        print("[CueAccess30] actual mesh vertices verified=\(tested), minimum rail gap=\(minimumGap*1000) mm")
    }

    @MainActor
    func testRearTouchingBreakFindsReachableHighContact() throws {
        let scene=AngleTrainingScene();scene.setupScene()
        let runner=BreakFlowRunner(scene:scene,game:.nineBall,seed:42)
        runner.rackUp()
        let cue=try XCTUnwrap(scene.allBallNodes[PositionPlayBall.cueKey])
        cue.position=SCNVector3(0.7,scene.surfaceY+r,0)
        scene.showBall(key:"_15",scenePosition:SCNVector3(0.7+2*r,scene.surfaceY+r,0))
        let access=try XCTUnwrap(scene.cueStrikeAccess(aim:SCNVector3(-1,0,0)))
        XCTAssertFalse(access.isAvailable(spinX:0,spinY:-0.5))
        XCTAssertNotNil(access.resolvedPose(spinX:0,spinY:0.5))
        runner.spinY = -0.5
        runner.breakNow()
        XCTAssertEqual(runner.phase,.computing)
        XCTAssertGreaterThan(runner.spinY,-0.5)
        XCTAssertTrue(access.isAvailable(spinX:runner.spinX,spinY:runner.spinY))
    }

    @MainActor
    func testSpinPadRestrictionVisuals() throws {
        let access=CueStrikeAccess(cue:SCNVector3(-1.21,0.8+r,0.2),aim:SCNVector3(1,0,0),obstacles:[],surfaceY:0.8)
        for restricted in [false,true] {
            let card=BTSpinPadCard(spinX:.constant(0),spinY:.constant(-0.35),tableWidth:264,
                strikeAccess:restricted ? access : nil,usesFixedLayout:true,onClose:{})
            let host=UIHostingController(rootView:card)
            let window=UIWindow(frame:CGRect(x:0,y:0,width:320,height:320))
            window.rootViewController=host;window.makeKeyAndVisible()
            host.view.frame=window.bounds;host.view.backgroundColor = .darkGray
            host.view.setNeedsLayout();host.view.layoutIfNeeded()
            RunLoop.main.run(until:Date().addingTimeInterval(0.15))
            let image=UIGraphicsImageRenderer(bounds:window.bounds).image { _ in
                host.view.drawHierarchy(in:window.bounds,afterScreenUpdates:true)
            }
            let attachment=XCTAttachment(image:image);attachment.name=restricted ? "restricted-spin-pad" : "baseline-spin-pad"
            attachment.lifetime = .keepAlways;add(attachment)
            window.isHidden=true
        }
    }

    // MARK: - B. Collision guard — separation latch

    /// Soft/normal forward departure from the **strike point** must NOT false-trigger.
    /// Uses the same tipOffset vs (R+tipR+margin) envelope that caused the v≲1.4 regression.
    /// Evidence: build/cue-clearance-evidence/rework_latch_draft.txt
    func test_collision_softForward_noFalsePositive() {
        let strike = SCNVector3(0, y, 0)
        let aim = SCNVector3(1, 0, 0)
        let elev: Float = 0.05
        let endPull = CueStroke.followThroughPull
        let velocities: [Float] = [0.4, 0.6, 0.8, 1.0, 1.2, 1.5, 2.0, 3.0]
        for v in velocities {
            let tStar = CueClearance.firstCollisionTime(
                strikePosition: strike,
                aimDirection: aim,
                elevation: elev,
                endPull: endPull,
                holdDuration: 1.5,
                ballsAt: { t in
                    // Cue starts at strike (τ=0 contact envelope) and coasts +aim then stops.
                    ["cue": Self.ballForwardThenStop(t: t, v: v, y: self.y)]
                }
            )
            XCTAssertNil(tStar, "v=\(v) forward-only must not false-trigger (separation latch)")
        }
    }

    /// After separating forward, cue draws back into the held shaft → non-nil t*.
    func test_collision_drawBackAfterSeparate_captured() {
        let strike = SCNVector3(0, y, 0)
        let aim = SCNVector3(1, 0, 0)
        let elev: Float = 0.05
        let tStar = CueClearance.firstCollisionTime(
            strikePosition: strike,
            aimDirection: aim,
            elevation: elev,
            endPull: CueStroke.followThroughPull,
            holdDuration: 1.5,
            ballsAt: { t in
                ["cue": Self.ballDrawBack(t: t, y: self.y)]
            }
        )
        XCTAssertNotNil(tStar, "draw-back after separation must be captured")
        if let t = tStar {
            XCTAssertGreaterThan(t, 0.15, "must not fire in the contact envelope")
            XCTAssertLessThan(t, 1.7)
        }
    }

    /// Object ball starts outside (latch armed) and returns into the shaft.
    func test_collision_objectBallReturnsIntoShaft() {
        let strike = SCNVector3(0, y, 0)
        let aim = SCNVector3(1, 0, 0)
        let elev: Float = 0.05
        let tStar = CueClearance.firstCollisionTime(
            strikePosition: strike,
            aimDirection: aim,
            elevation: elev,
            endPull: CueStroke.followThroughPull,
            holdDuration: 1.5,
            ballsAt: { t in
                [
                    "cue": SCNVector3(0.20, self.y, 0),  // parked clear of tip
                    "object": SCNVector3(0.50 - 0.40 * Float(t), self.y, 0)
                ]
            }
        )
        XCTAssertNotNil(tStar, "returning object ball into shaft must be detected")
    }

    // MARK: - B2. SceneKit euler cross-check

    /// `CueClearance.shaftSegment` must match a real `SCNNode` with the same
    /// `position` + `eulerAngles = (−elev, yaw, 0)` as the render path.
    func test_shaftSegment_matchesSceneKitNode() {
        let cases: [(yawDeg: Float, elevDeg: Float, pull: Float)] = [
            (0, 5, 0),
            (37, 30, -0.05),
            (-120, 15, CueStroke.followThroughPull)
        ]
        let scene = SCNScene()
        let node = SCNNode()
        scene.rootNode.addChildNode(node)

        for c in cases {
            let yaw = c.yawDeg * .pi / 180
            let elev = c.elevDeg * .pi / 180
            // Reconstruct aim/back from yaw the same way CueStick does:
            // yaw = atan2(back.x, back.z), back = −aim.
            let back = SCNVector3(sin(yaw), 0, cos(yaw))
            let aim = SCNVector3(-back.x, 0, -back.z)
            let pivot = SCNVector3(0.12, y, -0.07)

            node.position = pivot
            node.eulerAngles = SCNVector3(-elev, yaw, 0)

            let tipZ = CueClearance.tipOffset + c.pull
            let buttZ = tipZ + CueClearance.shaftLength
            let scnTip = node.convertPosition(SCNVector3(0, 0, tipZ), to: nil)
            let scnButt = node.convertPosition(SCNVector3(0, 0, buttZ), to: nil)
            let seg = CueClearance.shaftSegment(
                strikePosition: pivot, aimDirection: aim,
                elevation: elev, pullBack: c.pull
            )
            XCTAssertEqual(seg.tip.x, scnTip.x, accuracy: 1e-5, "tip.x yaw=\(c.yawDeg) elev=\(c.elevDeg)")
            XCTAssertEqual(seg.tip.y, scnTip.y, accuracy: 1e-5, "tip.y")
            XCTAssertEqual(seg.tip.z, scnTip.z, accuracy: 1e-5, "tip.z")
            XCTAssertEqual(seg.butt.x, scnButt.x, accuracy: 1e-5, "butt.x")
            XCTAssertEqual(seg.butt.y, scnButt.y, accuracy: 1e-5, "butt.y")
            XCTAssertEqual(seg.butt.z, scnButt.z, accuracy: 1e-5, "butt.z")
        }
    }

    // MARK: - C. Follow-through clamp

    func test_followThrough_clampedByForwardBall() {
        let cue = SCNVector3(0, y, 0)
        let aim = SCNVector3(1, 0, 0)
        let obstacle = SCNVector3(2 * r + 0.01, y, 0)
        let clamped = CueStroke.clampedFollowThroughPull(
            cueBallPosition: cue, aimDirection: aim, obstacleCenters: [obstacle]
        )
        // Tip starts at -29.575mm; target rear surface minus 7.5mm
        // tip+margin is at +31.075mm: 60.65mm travel, less the 0.01mm numerical reserve.
        XCTAssertEqual(clamped, -0.06064, accuracy: 1e-6)
        XCTAssertGreaterThan(clamped, CueStroke.followThroughPull)

        let tipPast = -(CueClearance.tipOffset + clamped)
        let obstacleSurface = (2 * r + 0.01) - r
        XCTAssertLessThan(tipPast, obstacleSurface)
        let tipPos = SCNVector3(tipPast, y, 0)
        let dist = abs(tipPos.x - obstacle.x)
        XCTAssertGreaterThanOrEqual(dist, r + CueClearance.tipRadius - 1e-4)
    }

    func testTouchingBallFollowThroughGeometryMatrix() throws {
        var count=0
        for bearing in stride(from:0.0,through:180.0,by:15) {
            for spinX in [-0.35,0,0.35] {
                for spinY in [-0.35,0,0.35] {
                    let angle=Float(bearing)*Float.pi/180
                    let ball=SCNVector3(2*r*cosf(angle),y,2*r*sinf(angle))
                    let access=CueStrikeAccess(cue:SCNVector3(0,y,0),aim:SCNVector3(1,0,0),obstacles:[ball],surfaceY:0.8)
                    let solved=access.resolvedPose(spinX:spinX,spinY:spinY)
                    if bearing <= 90 { XCTAssertNotNil(solved,"Front/side touching must not falsely block a clear address pose") }
                    guard let pose=solved else { continue }
                    let pull=CueStroke.clampedFollowThroughPull(cueBallPosition:pose.pivot,aimDirection:access.aim,
                        obstacleCenters:[ball],elevation:pose.elevation,tipInset:pose.inset,surfaceY:0.8)
                    let stick=CueStick()
                    for step in 0...20 {
                        stick.update(cueBallPosition:pose.pivot,aimDirection:access.aim,pullBack:pull*Float(step)/20,
                            elevation:pose.elevation,tipInset:pose.inset)
                        // Independent SceneKit transform and finite-segment projection.
                        for section in CueSection.fallback {
                            let a=stick.rootNode.convertPosition(SCNVector3(0,0,CueClearance.tipOffset-pose.inset+section.start),to:nil)
                            let b=stick.rootNode.convertPosition(SCNVector3(0,0,CueClearance.tipOffset-pose.inset+section.end),to:nil)
                            let v=SCNVector3(b.x-a.x,b.y-a.y,b.z-a.z)
                            let d=SCNVector3(ball.x-a.x,ball.y-a.y,ball.z-a.z)
                            let u=max(0,min(1,(d.x*v.x+d.y*v.y+d.z*v.z)/(v.x*v.x+v.y*v.y+v.z*v.z)))
                            let distance=sqrtf(powf(d.x-u*v.x,2)+powf(d.y-u*v.y,2)+powf(d.z-u*v.z,2))
                            XCTAssertGreaterThanOrEqual(distance,r+section.radius+CueClearance.ballClearance-0.00001)
                        }
                    }
                    count += 1
                }
            }
        }
        XCTAssertGreaterThan(count,30)
        print("[TouchingBalls] safe poses=\(count), 21 stroke samples per pose")
    }

    @MainActor
    func testTouchingBallsLoadedMeshAndViews() throws {
        let scene=AngleTrainingScene();scene.setupScene();scene.hideAllBalls()
        let cue=SCNVector3(0,scene.surfaceY+r,0), aim=SCNVector3(1,0,0)
        scene.showBall(key:PositionPlayBall.cueKey,scenePosition:cue)
        let stick=try XCTUnwrap(scene.cueStick)
        var vertices=0,poses=0,minimum=Float.infinity
        for bearing: Float in [0,45,90,135,180] {
            let theta=bearing * .pi/180
            let ball=SCNVector3(2*r*cosf(theta),cue.y,2*r*sinf(theta))
            scene.showBall(key:"_1",scenePosition:ball)
            let access=try XCTUnwrap(scene.cueStrikeAccess(aim:aim))
            for spin: Double in [-0.5,0,0.5] {
                guard let pose=access.resolvedPose(spinX:0,spinY:spin) else { continue }
                let end=CueStroke.clampedFollowThroughPull(cueBallPosition:pose.pivot,aimDirection:aim,
                    obstacleCenters:[ball],elevation:pose.elevation,tipInset:pose.inset,
                    surfaceY:scene.surfaceY,profile:stick.clearanceProfile)
                for pull: Float in [0,0.15,end/2,end] {
                    stick.update(cueBallPosition:pose.pivot,aimDirection:aim,pullBack:pull,elevation:pose.elevation,tipInset:pose.inset)
                    stick.show()
                    stick.rootNode.enumerateHierarchy { node,_ in
                        for source in node.geometry?.sources(for:.vertex) ?? [] {
                            guard source.usesFloatComponents,source.bytesPerComponent==4 else { continue }
                            source.data.withUnsafeBytes { bytes in
                                for i in 0..<source.vectorCount {
                                    let offset=source.dataOffset+i*source.dataStride
                                    let p=node.convertPosition(SCNVector3(bytes.loadUnaligned(fromByteOffset:offset,as:Float.self),
                                        bytes.loadUnaligned(fromByteOffset:offset+4,as:Float.self),bytes.loadUnaligned(fromByteOffset:offset+8,as:Float.self)),to:scene.rootNode)
                                    let gap=sqrtf(powf(p.x-ball.x,2)+powf(p.y-ball.y,2)+powf(p.z-ball.z,2))-r
                                    minimum=min(minimum,gap)
                                    XCTAssertGreaterThanOrEqual(gap,CueClearance.ballClearance-0.00001)
                                    XCTAssertGreaterThan(p.y,scene.surfaceY)
                                    vertices += 1
                                }
                            }
                        }
                    }
                    if spin == 0 && (pull == 0 || pull == end) {
                        let camera=SCNNode();camera.camera=SCNCamera();camera.camera?.zNear=0.001
                        camera.camera?.fieldOfView=34;camera.position=SCNVector3(-0.1,scene.surfaceY+0.25,0.42)
                        scene.rootNode.addChildNode(camera)
                        camera.look(at:SCNVector3(-0.01,scene.surfaceY+0.035,0),up:SCNVector3(0,1,0),localFront:SCNVector3(0,0,-1))
                        let renderer=SCNRenderer(device:nil,options:nil);renderer.scene=scene;renderer.pointOfView=camera
                        // This is a stationary-obstacle clearance probe, not a physics
                        // replay. Do not leave the departed cue ball frozen in the shaft.
                        let cueNode=scene.allBallNodes[PositionPlayBall.cueKey]
                        let wasHidden=cueNode?.isHidden ?? false
                        if pull != 0 { cueNode?.isHidden=true }
                        SCNTransaction.flush()
                        let image=renderer.snapshot(atTime:0,with:CGSize(width:900,height:650),antialiasingMode:.multisampling4X)
                        cueNode?.isHidden=wasHidden
                        let attachment=XCTAttachment(image:image)
                        attachment.name="touching-\(Int(bearing))-\(pull == 0 ? "aim" : "follow")"
                        attachment.lifetime = .keepAlways;add(attachment);camera.removeFromParentNode()
                    }
                }
                poses += 1
            }
        }
        XCTAssertGreaterThanOrEqual(poses,8)
        XCTAssertGreaterThan(vertices,10000)
        print("[TouchingMesh] poses=\(poses) vertices=\(vertices) minimumGapMM=\(minimum*1000)")
    }

    @MainActor
    func testCrownContactAndFrozenAccess() throws {
        for model in [false,true] {
            let scene=AngleTrainingScene();scene.setupScene();scene.hideAllBalls()
            let stick=model ? try XCTUnwrap(scene.cueStick) : CueStick()
            let cue=SCNVector3(0,scene.surfaceY+r,0),aim=SCNVector3(1,0,0)
            for degrees:Float in [0,15,30] {
                let access=CueStrikeAccess(cue:cue,aim:aim,obstacles:[],surfaceY:scene.surfaceY,profile:stick.clearanceProfile)
                for (sideSpin,spin) in [(0.0,-0.5),(0,0),(0,0.5),(-0.35,-0.35),(-0.35,0.35),(0.35,-0.35),(0.35,0.35)] {
                    let pose=access.pose(spinX:sideSpin,spinY:spin,elevation:degrees * .pi/180)
                    stick.update(cueBallPosition:pose.pivot,aimDirection:aim,elevation:pose.elevation,tipInset:pose.inset)
                    let back=SCNVector3(-cosf(pose.elevation),sinf(pose.elevation),0)
                    let pole=stick.rootNode.convertPosition(SCNVector3(0,0,CueClearance.tipOffset),to:nil)
                    let rho=CuePhysics.tipCurvatureRadius
                    let center=SCNVector3(pole.x+rho*back.x,pole.y+rho*back.y,pole.z+rho*back.z)
                    XCTAssertEqual(sqrtf(powf(center.x-cue.x,2)+powf(center.y-cue.y,2)+powf(center.z-cue.z,2)),r+rho,accuracy:0.00011)
                    XCTAssertEqual(pose.contact.y, cue.y+r*(sinf(pose.elevation)*sqrtf(1-Float(spin*spin+sideSpin*sideSpin))+cosf(pose.elevation)*Float(spin)),accuracy:1e-6)
                    var nearest=Float.infinity
                    stick.rootNode.enumerateHierarchy { node,_ in
                        for vertex in CueStick.renderedVertices(node) {
                            let v=node.convertPosition(vertex,to:nil)
                            let distance=sqrtf(powf(v.x-cue.x,2)+powf(v.y-cue.y,2)+powf(v.z-cue.z,2))-r
                            nearest=min(nearest,distance)
                            XCTAssertGreaterThanOrEqual(distance,-0.00005,"Rendered crown/body must not enter the cue ball")
                        }
                    }
                    XCTAssertLessThan(nearest,0.0005,"Rendered tip must actually approach contact, not float away")
                }
            }
            for obstacle in [false,true] {
                let position=obstacle ? cue : SCNVector3(-1.27+r,cue.y,0)
                let balls=obstacle ? [SCNVector3(-2*r,cue.y,0)] : []
                let access=CueStrikeAccess(cue:position,aim:aim,obstacles:balls,surfaceY:scene.surfaceY,profile:stick.clearanceProfile)
                let high=try XCTUnwrap(access.resolvedPose(spinX:0,spinY:0.5))
                XCTAssertLessThan(high.elevation,CueStrikeAccess.maximumElevation)
                XCTAssertFalse(access.isAvailable(spinX:0,spinY:-0.5))
                print("[CrownAccess] model=\(model) rearBall=\(obstacle) highDegrees=\(high.elevation*180 / .pi)")
                if model {
                    scene.hideAllBalls();scene.showBall(key:PositionPlayBall.cueKey,scenePosition:position)
                    if let ball=balls.first { scene.showBall(key:"_1",scenePosition:ball) }
                    stick.update(cueBallPosition:high.pivot,aimDirection:aim,elevation:high.elevation,tipInset:high.inset);stick.show()
                    let marker=SCNNode(geometry:SCNSphere(radius:0.0007));marker.geometry?.firstMaterial?.diffuse.contents=UIColor.red
                    marker.position=high.contact;scene.rootNode.addChildNode(marker)
                    let camera=SCNNode();camera.camera=SCNCamera();camera.camera?.fieldOfView=34;camera.camera?.zNear=0.001
                    camera.position=SCNVector3(position.x-0.06,scene.surfaceY+0.17,0.36)
                    scene.rootNode.addChildNode(camera)
                    camera.look(at:SCNVector3(position.x-0.05,scene.surfaceY+0.055,0),up:SCNVector3(0,1,0),localFront:SCNVector3(0,0,-1))
                    let renderer=SCNRenderer(device:nil,options:nil);renderer.scene=scene;renderer.pointOfView=camera
                    SCNTransaction.flush()
                    let image=renderer.snapshot(atTime:0,with:CGSize(width:1000,height:700),antialiasingMode:.multisampling4X)
                    let attachment=XCTAttachment(image:image);attachment.name=obstacle ? "crown-rear-touching-high" : "crown-frozen-rail-high"
                    attachment.lifetime = .keepAlways;add(attachment);camera.removeFromParentNode();marker.removeFromParentNode()
                }
            }
        }
    }

    func testTouchingFrontAndSideTravel() {
        let pivot=SCNVector3(0,y,0),aim=SCNVector3(1,0,0)
        let front=CueClearance.forwardSurfaceGap(cueBallPosition:pivot,aimDirection:aim,
            obstacleCenters:[SCNVector3(2*r,y,0)])
        XCTAssertEqual(front,0.05064,accuracy:1e-6)
        let side=CueClearance.forwardSurfaceGap(cueBallPosition:pivot,aimDirection:aim,
            obstacleCenters:[SCNVector3(0,y,2*r)])
        XCTAssertEqual(side,Float.greatestFiniteMagnitude)
        // Moving along an elevated, offset axis changes the real available travel.
        let shifted=CueClearance.forwardSurfaceGap(cueBallPosition:pivot,aimDirection:aim,
            obstacleCenters:[SCNVector3(2*r,y,0)],tipInset:0.004)
        XCTAssertEqual(front-shifted,0.004,accuracy:1e-5)
    }

    func test_followThrough_noObstacleUnclamped() {
        let cue = SCNVector3(0, y, 0)
        let aim = SCNVector3(1, 0, 0)
        let pull = CueStroke.clampedFollowThroughPull(
            cueBallPosition: cue, aimDirection: aim, obstacleCenters: []
        )
        XCTAssertEqual(pull, CueStroke.followThroughPull, accuracy: 1e-6)
    }

    // MARK: - Regression: pullBack literals (v=1.5)

    /// Approved single-rehearsal contract (2026-10-14), replacing the old direct stroke.
    /// Soft-shot values are independent literal phase midpoints in metres/seconds.
    func test_singleRehearsal_literalSoftShotSamples() {
        let samples: [(Double, Float)] = [
            (0, 0.003), (0.22, 0.018), (0.44, 0.033),
            (0.62, 0.018), (0.80, 0.003), (0.925, 0.003),
            (1.05, 0.003), (1.325, 0.034), (1.60, 0.065),
            (1.69, 0.065), (1.78, 0.065), (1.91, 0.04875), (2.04, 0)
        ]
        for (time, pull) in samples {
            XCTAssertEqual(CueStroke.pullBack(at: time, velocity: 0.5), pull,
                           accuracy: 1e-6, "time=\(time)")
        }
        XCTAssertEqual(CueStroke.totalDuration(velocity: 0.5), 2.04, accuracy: 1e-6)
    }

    func test_singleRehearsal_oneRoundTripBeforeDeliveryAtEverySpeed() {
        for v: Float in [0.5, 1, 1.5, 3, 6, 8, 10] {
            let timing = CueStroke.timing(velocity: v)
            var directions: [Int] = []
            var previous = CueStroke.pullBack(at: 0, velocity: v)
            for frame in 1...4000 {
                let time = timing.contactTime * Double(frame) / 4000
                let pull = CueStroke.pullBack(at: time, velocity: v)
                XCTAssertGreaterThanOrEqual(pull, 0)
                XCTAssertLessThanOrEqual(pull, CueStroke.maximumPullBack + 1e-6)
                if time < timing.deliveryStart { XCTAssertGreaterThanOrEqual(pull, 0.003 - 1e-6) }
                if frame < 4000 { XCTAssertGreaterThan(pull, 0, "Early contact at v=\(v)") }
                let delta = pull - previous
                if abs(delta) > 1e-7 {
                    let direction = delta > 0 ? 1 : -1
                    if directions.last != direction { directions.append(direction) }
                }
                previous = pull
            }
            XCTAssertEqual(directions, [1, -1, 1, -1], "Exactly one rehearsal then delivery, v=\(v)")
            XCTAssertEqual(previous, 0)
        }
    }

    func test_singleRehearsal_amplitudeAndPreparationGrowWithSpeed() {
        var previous = CueStroke.timing(velocity: 0.5)
        for index in 1...95 {
            let current = CueStroke.timing(velocity: 0.5 + Float(index) / 10)
            XCTAssertGreaterThan(current.rehearsalDistance, previous.rehearsalDistance)
            XCTAssertGreaterThan(current.pullBackDistance, previous.pullBackDistance)
            XCTAssertGreaterThan(current.deliveryStart, previous.deliveryStart)
            XCTAssertLessThan(current.rehearsalDistance + CueStroke.addressPull, current.pullBackDistance)
            XCTAssertLessThanOrEqual(current.contactTime, 2.6)
            previous = current
        }
        XCTAssertEqual(previous.rehearsalDistance, 0.20, accuracy: 1e-6)
        XCTAssertEqual(previous.pullBackDistance, 0.32, accuracy: 1e-6)
        XCTAssertEqual(previous.contactTime, 2.594, accuracy: 1e-6)
        XCTAssertEqual(CueStroke.pullBackDistance(velocity: 20), 0.32, accuracy: 1e-6)
    }

    @MainActor
    func test_rehearsalPreference_defaultsOffAndPersistsIndependently() throws {
        let name = "CueRehearsalTests-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let preferences = UserPreferences(defaults: defaults)
        XCTAssertFalse(preferences.cueRehearsalEnabled)
        XCTAssertFalse(CueRehearsalPreference.isEnabled(in: defaults))
        let separation = preferences.showSeparationAngle
        preferences.cueRehearsalEnabled = false
        XCTAssertFalse(CueRehearsalPreference.isEnabled(in: defaults))
        XCTAssertFalse(UserPreferences(defaults: defaults).cueRehearsalEnabled)
        XCTAssertEqual(preferences.showSeparationAngle, separation)
        preferences.cueRehearsalEnabled = true
        XCTAssertTrue(UserPreferences(defaults: defaults).cueRehearsalEnabled)
    }

    func test_rehearsalDisabled_removesOnlyPreparationAndKeepsFinalStrokeIdentical() {
        for velocity: Float in [0.5, 1.5, 3, 6, 10] {
            let full = CueStroke.timing(velocity: velocity)
            let direct = CueStroke.timing(velocity: velocity, rehearsalEnabled: false)
            let removed = full.rehearsalDuration + full.addressPause
            XCTAssertEqual(full.contactTime - direct.contactTime, removed, accuracy: 1e-10)
            XCTAssertEqual(direct.backswingStart, 0)
            XCTAssertEqual(direct.backPause, full.backPause)
            XCTAssertEqual(direct.pullBackDistance, full.pullBackDistance)
            XCTAssertEqual(direct.forwardDuration, full.forwardDuration)
            // Compare the entire remaining trajectory, not just timing fields.
            for frame in 0...500 {
                let time = Double(frame) / 500 * direct.contactTime
                let without = CueStroke.pullBack(at: time, velocity: velocity, rehearsalEnabled: false)
                let with = CueStroke.pullBack(at: time + removed, velocity: velocity)
                XCTAssertEqual(without, with, accuracy: 1e-6)
            }
            XCTAssertEqual(CueStroke.pullBack(at: -1, velocity: velocity, rehearsalEnabled: false), CueStroke.addressPull)
            let epsilon = 1e-6
            let incoming = CueStroke.pullBack(at: direct.contactTime - epsilon, velocity: velocity,
                                             rehearsalEnabled: false) / Float(epsilon)
            XCTAssertEqual(incoming, velocity, accuracy: velocity * 0.002)
        }
    }

    func test_singleRehearsal_revisedTempoAndLongerFinalBackswing() {
        // Review anchors from the approved slower / longer revision, in SI units.
        let medium = CueStroke.timing(velocity: 3)
        XCTAssertEqual(medium.rehearsalDuration, 0.878947, accuracy: 1e-5)
        XCTAssertEqual(medium.rehearsalDistance, 0.088428, accuracy: 1e-5)
        XCTAssertEqual(medium.pullBackDistance, 0.165159, accuracy: 1e-5)
        XCTAssertEqual(medium.backswingDuration, 0.648195, accuracy: 1e-5)
        for v: Float in [0.5, 1, 3, 6, 8, 10] {
            let p = CueStroke.timing(velocity: v)
            let strength = Double((v - 0.5) / 9.5)
            let oldDuration = 0.45 + 0.15 * strength
            let oldBackswing = 0.05 + 0.23 * pow(strength, 0.8)
            XCTAssertGreaterThan(p.rehearsalDuration / oldDuration, 1.7)
            XCTAssertGreaterThan(Double(p.pullBackDistance), oldBackswing)
        }
    }

    func test_singleRehearsal_finalDeliveryHasConstantAcceleration() {
        for v: Float in [0.5, 1.5, 3, 6, 10] {
            let p = CueStroke.timing(velocity: v)
            let dt = p.forwardDuration / 10
            let samples = (0...10).map {
                Double(CueStroke.pullBack(at: p.deliveryStart + Double($0) * dt, velocity: v))
            }
            let expected = Double(v) * Double(v) / (2 * Double(p.pullBackDistance))
            for index in 1..<10 {
                let secondDifference = samples[index + 1] - 2.0 * samples[index] + samples[index - 1]
                let acceleration = -secondDifference / (dt * dt)
                XCTAssertEqual(acceleration, expected, accuracy: expected * 0.001)
            }
            XCTAssertEqual(p.velocity, v, "Selected contact speed must not be rescaled")
            XCTAssertEqual(samples.last!, 0, accuracy: 1e-6)
        }
    }

    func test_singleRehearsal_pausesAndTransitionsAreContinuous() {
        let epsilon = 1e-5
        for v: Float in [0.5, 3, 10] {
            let p = CueStroke.timing(velocity: v)
            for time in [p.rehearsalBackDuration, p.rehearsalDuration, p.backswingStart,
                         p.backPauseStart, p.deliveryStart] {
                let left = CueStroke.pullBack(at: time - epsilon, velocity: v)
                let at = CueStroke.pullBack(at: time, velocity: v)
                let right = CueStroke.pullBack(at: time + epsilon, velocity: v)
                XCTAssertEqual(left, at, accuracy: 1e-6)
                XCTAssertEqual(right, at, accuracy: 1e-6)
                XCTAssertLessThan(abs((right - left) / Float(2 * epsilon)), 0.01)
            }
            XCTAssertEqual(CueStroke.pullBack(at: p.rehearsalDuration + p.addressPause / 2, velocity: v), 0.003, accuracy: 1e-6)
            XCTAssertEqual(CueStroke.pullBack(at: p.backPauseStart + p.backPause / 2, velocity: v), p.pullBackDistance, accuracy: 1e-6)
        }
    }

    func test_singleRehearsal_contactSpeedAndFollowThroughAreContinuous() {
        let epsilon = 1e-6
        for v: Float in [0.5, 1.5, 3, 8, 10] {
            let contact = CueStroke.totalDuration(velocity: v)
            let incoming = CueStroke.pullBack(at: contact - epsilon, velocity: v) / Float(epsilon)
            XCTAssertEqual(incoming, v, accuracy: v * 0.002)
            let end = CueStroke.desiredFollowThroughPull(velocity: v)
            for limit in [end, end / 2] {
                let outgoing = -CueStroke.followThrough(at: epsilon, endPull: limit, velocity: v) / Float(epsilon)
                XCTAssertEqual(outgoing, v, accuracy: v * 0.002)
                var previous: Float = 0
                for frame in 0...200 {
                    let time = Double(frame) / 1000
                    let pull = CueStroke.followThrough(at: time, endPull: limit, velocity: v)
                    XCTAssertLessThanOrEqual(pull, previous + 1e-7)
                    XCTAssertGreaterThanOrEqual(pull, limit)
                    XCTAssertEqual(CueClearance.pullBackAfterContact(tau: time, endPull: limit, velocity: v), pull)
                    previous = pull
                }
                XCTAssertEqual(previous, limit)
            }
            XCTAssertEqual(CueStroke.followThrough(at: 0.1, endPull: 0, velocity: v), 0)
        }
    }

    // MARK: - Shaft radius smoke

    func test_shaftRadius_monotoneTipToButt() {
        let rTip = CueClearance.shaftRadius(atDistanceAlongBack: r)
        let rMid = CueClearance.shaftRadius(atDistanceAlongBack: r + 0.5)
        let rButt = CueClearance.shaftRadius(
            atDistanceAlongBack: r + CueClearance.maxPullBack + CueClearance.shaftLength
        )
        XCTAssertEqual(rTip, CueClearance.tipRadius, accuracy: 1e-5)
        XCTAssertEqual(rButt, CueClearance.buttRadius, accuracy: 1e-5)
        XCTAssertLessThan(rTip, rMid)
        XCTAssertLessThan(rMid, rButt)
    }

    // MARK: - Trajectory helpers (realistic contact-neighbourhood kinematics)

    /// Coast +aim with constant decel over 0.4 s, then rest (never returns to origin).
    private static func ballForwardThenStop(t: TimeInterval, v: Float, y: Float) -> SCNVector3 {
        let stopT: Float = 0.4
        let a = v / stopT
        let tf = Float(t)
        let x: Float
        if tf <= stopT {
            x = v * tf - 0.5 * a * tf * tf
        } else {
            x = v * stopT - 0.5 * a * stopT * stopT
        }
        return SCNVector3(x, y, 0)
    }

    /// Forward for 0.25 s at 1.2 m/s (separates from tip), then reverse at 0.55 m/s into shaft.
    private static func ballDrawBack(t: TimeInterval, y: Float) -> SCNVector3 {
        let tRev: Float = 0.25
        let vFwd: Float = 1.2
        let vBack: Float = 0.55
        let tf = Float(t)
        let x: Float
        if tf < tRev {
            x = vFwd * tf
        } else {
            x = vFwd * tRev - vBack * (tf - tRev)
        }
        return SCNVector3(x, y, 0)
    }
}


extension CueClearanceTests {
    @MainActor
    func test_singleRehearsal_realtimeContactOnceAndCancellation() async throws {
        try await verifyRealtimeRehearsal(enabled: true)
    }

    @MainActor
    func test_rehearsalDisabled_realtimeFreezesPreferenceAndContactsOnce() async throws {
        try await verifyRealtimeRehearsal(enabled: false)
    }

    @MainActor
    private func verifyRealtimeRehearsal(enabled: Bool) async throws {
        let previous = UserDefaults.standard.object(forKey: CueRehearsalPreference.key)
        defer { UserDefaults.standard.set(previous, forKey: CueRehearsalPreference.key) }
        UserDefaults.standard.set(enabled, forKey: CueRehearsalPreference.key)
        let scene = AngleTrainingScene(); scene.setupScene(mobileRendering: true); scene.hideAllBalls()
        let cuePosition = SCNVector3(0, scene.surfaceY + AngleSceneCalculator.ballRadius, 0)
        let aim = SCNVector3(1, 0, 0)
        scene.showBall(key: PositionPlayBall.cueKey, scenePosition: cuePosition)
        scene.updateCueStick(cueBallPosition: cuePosition, aimDirection: aim)
        let stick = try XCTUnwrap(scene.cueStick)
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = scene; renderer.pointOfView = scene.cameraNode
        let size = CGSize(width: 480, height: 320)
        let velocity: Float = 3
        let timing = CueStroke.timing(velocity: velocity, rehearsalEnabled: enabled)
        var contacts = 0
        _ = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .none)
        scene.runCueStroke(strikePosition: cuePosition, aim: aim, velocity: velocity) { contacts += 1 }
        XCTAssertFalse(stick.rootNode.isHidden)
        let contactFrames = Int(ceil(timing.contactTime * 60))
        for frame in 1...(contactFrames + 20) {
            let time = Double(frame) / 60
            let picture = renderer.snapshot(atTime: time, with: size, antialiasingMode: .none)
            await Task.yield()
            if frame == 2 { UserDefaults.standard.set(!enabled, forKey: CueRehearsalPreference.key) }
            if time < timing.contactTime { XCTAssertEqual(contacts, 0, "Premature launch on frame \(frame)") }
            if [1, 16, 30, 45, 65, contactFrames, contactFrames + 12].contains(frame) {
                let attachment=XCTAttachment(image:picture)
                attachment.name="realtime-\(enabled ? "on" : "off")-frame-\(frame)"
                attachment.lifetime = .keepAlways;add(attachment)
            }
        }
        // The callback is enqueued onto the main actor, as in the actual app.
        for _ in 0..<5 { await Task.yield() }
        XCTAssertEqual(contacts, 1)
        scene.hideCueStick()
        contacts = 0
        UserDefaults.standard.set(enabled, forKey: CueRehearsalPreference.key)
        scene.updateCueStick(cueBallPosition: cuePosition, aimDirection: aim)
        scene.runCueStroke(strikePosition: cuePosition, aim: aim, velocity: velocity) { contacts += 1 }
        _ = renderer.snapshot(atTime: 5, with: size, antialiasingMode: .none)
        scene.hideCueStick()
        for time in [5.5, 6.5, 8.0] {
            _ = renderer.snapshot(atTime: time, with: size, antialiasingMode: .none)
            await Task.yield()
        }
        XCTAssertEqual(contacts, 0, "Cancelled rehearsal must never fire")
        XCTAssertTrue(stick.rootNode.isHidden)
    }
}

extension CueClearanceTests {
    @MainActor
    func test_singleRehearsal_exportUsesSameContactTimeAtBothPlaybackSpeeds() throws {
        let file=try XCTUnwrap(Bundle.main.urls(forResourcesWithExtension:"json",subdirectory:"DrillBoards")?
            .sorted(by:{ $0.lastPathComponent<$1.lastPathComponent }).first(where:{ $0.lastPathComponent.hasPrefix("drill_c001__") }))
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        let source = try decoder.decode(PositionPlaySequence.self, from: Data(contentsOf:file))
        var step = try XCTUnwrap(source.steps.first)
        step.shot.velocity = 3
        let sequence = PositionPlaySequence(name: "Single rehearsal regression", initial: step.before, steps: [step])
        let previous = UserDefaults.standard.object(forKey: CueRehearsalPreference.key)
        defer { UserDefaults.standard.set(previous, forKey: CueRehearsalPreference.key) }
        for (enabled, speed, expectedStrokeFrames): (Bool, Float, Int) in [
            (true, 1, 51), (true, 2, 26), (false, 1, 24), (false, 2, 12)
        ] {
            UserDefaults.standard.set(enabled, forKey: CueRehearsalPreference.key)
            var options = SequenceVideoExporter.Options.card()
            options.size = CGSize(width: 480, height: 240)
            options.ballScale = 1
            options.fps = 24; options.playbackSpeed = speed
            options.setupHold = 0.05; options.tailHold = 0.05
            var phases: [String: Int] = [:]
            var phase = ""
            options.phaseFrameObserver = { _, current in
                phase = current; phases[current, default: 0] += 1
            }
            var frames = 0
            try SequenceVideoExporter.renderFrames(sequence: sequence, options: options) { frame in
                frames += 1
                // Even a change during export must not alter its frozen timeline.
                if frames == 1 { UserDefaults.standard.set(!enabled, forKey: CueRehearsalPreference.key) }
                let count = phases[phase, default: 0]
                if phase == "stroke", [1, expectedStrokeFrames / 4, expectedStrokeFrames / 2, expectedStrokeFrames - 1].contains(count) {
                    let attachment=XCTAttachment(image:UIImage(cgImage:frame))
                    attachment.name="export-\(enabled ? "on" : "off")-\(Int(speed))x-stroke-\(count)"
                    attachment.lifetime = .keepAlways;add(attachment)
                }
            }
            XCTAssertEqual(phases["stroke"], expectedStrokeFrames)
            XCTAssertGreaterThan(phases["motion", default: 0], 0)
            XCTAssertGreaterThan(frames, expectedStrokeFrames)
        }
    }
}

/// Wave7: actual production gap/access calls versus a frozen transitive reference.
/// X-Z horizontal, Y up, metres. Counts are from separately instrumented exact
/// test copies, never presented as counters injected into production.
@MainActor
final class ForwardGapRadiusBoundTests: XCTestCase {
    private struct Input {
        var name: String
        var pivot = SCNVector3(0, 0.8 + AngleSceneCalculator.ballRadius, 0)
        var aim = SCNVector3(1, 0, 0)
        var elevation: Float = 0.05
        var inset: Float = 0
        var obstacles: [SCNVector3] = []
        var profile: [CueSection]
    }

    private func loadedProfile() throws -> [CueSection] {
        let model = try XCTUnwrap(TableModelLoader.loadTable(), "Bundled table must load")
        let node = try XCTUnwrap(model.cueStickNode, "Require the real USDZ cue, not fallback")
        let profile = CueStick(modelCueStickNode: node).clearanceProfile
        XCTAssertFalse(profile.isEmpty)
        return profile
    }

    private func old(_ input: Input) -> Float {
        ForwardGapWave7Reference.old(cueBallPosition: input.pivot, aimDirection: input.aim,
            obstacleCenters: input.obstacles, elevation: input.elevation, tipInset: input.inset, profile: input.profile)
    }
    private func current(_ input: Input) -> Float {
        CueClearance.forwardSurfaceGap(cueBallPosition: input.pivot, aimDirection: input.aim,
            obstacleCenters: input.obstacles, elevation: input.elevation, tipInset: input.inset, profile: input.profile)
    }
    private func check(_ input: Input, oldCounts: inout ForwardGapWave7Reference.Counts,
                       newCounts: inout ForwardGapWave7Reference.Counts,
                       file: StaticString = #filePath, line: UInt = #line) {
        let expected = old(input), actual = current(input)
        let measuredOld = ForwardGapWave7Reference.measuredOld(cueBallPosition: input.pivot, aimDirection: input.aim,
            obstacleCenters: input.obstacles, elevation: input.elevation, tipInset: input.inset,
            profile: input.profile, stats: &oldCounts)
        let measuredNew = ForwardGapWave7Reference.measuredNew(cueBallPosition: input.pivot, aimDirection: input.aim,
            obstacleCenters: input.obstacles, elevation: input.elevation, tipInset: input.inset,
            profile: input.profile, stats: &newCounts)
        XCTAssertEqual(actual.bitPattern, expected.bitPattern, input.name, file: file, line: line)
        XCTAssertEqual(measuredOld.bitPattern, expected.bitPattern, input.name + "/old counter copy", file: file, line: line)
        XCTAssertEqual(measuredNew.bitPattern, actual.bitPattern, input.name + "/new counter copy", file: file, line: line)
    }
    private func attach(_ name: String, _ value: [String: Any]) throws {
        let data = try JSONSerialization.data(withJSONObject: value, options: [.sortedKeys])
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
    private func vectorBits(_ value: SCNVector3) -> [UInt32] {
        [value.x, value.y, value.z].map(\.bitPattern)
    }
    private func bits(_ pose: CueStrikeAccess.Pose?) -> [UInt32]? {
        pose.map { vectorBits($0.pivot) + [$0.elevation.bitPattern, $0.inset.bitPattern] + vectorBits($0.contact) }
    }
    private func bits(_ pose: FrozenCueStrikeAccessWave7.Pose?) -> [UInt32]? {
        pose.map { vectorBits($0.pivot) + [$0.elevation.bitPattern, $0.inset.bitPattern] + vectorBits($0.contact) }
    }
    private func frozen(_ value: CueStrikeAccess) -> FrozenCueStrikeAccessWave7 {
        FrozenCueStrikeAccessWave7(cue: value.cue, aim: value.aim, obstacles: value.obstacles,
            surfaceY: value.surfaceY, profile: value.profile, fixedElevation: value.fixedElevation)
    }
    private func farBalls(y: Float) -> [SCNVector3] {
        (0..<15).map { index in
            SCNVector3(-0.9 + Float(index % 5) * 0.32, y, 0.18 + Float(index / 5) * 0.15)
        }
    }

    func testForwardGapBitPatternsForLoadedFallbackAndBoundaryInputs() throws {
        let real = try loadedProfile(), y: Float = 0.8 + AngleSceneCalculator.ballRadius
        var oldCounts = ForwardGapWave7Reference.Counts(), newCounts = ForwardGapWave7Reference.Counts()
        var cases = 0
        let directions = [SCNVector3(1, 0, 0), SCNVector3(-1, 0, 0), SCNVector3(0, 0, 1),
                          SCNVector3(0.6, 0.3, 0.8), SCNVector3Zero, SCNVector3(1e-8, 0, 0)]
        let ballSets = [[SCNVector3](), farBalls(y: y), [SCNVector3(-0.12, y, 0)],
                        [SCNVector3(0.04, y, 0), SCNVector3(-2, y, 0), SCNVector3(-0.2, y, 0.035)]]
        for (profileIndex, profile) in [real, CueSection.fallback].enumerated() {
            for (directionIndex, aim) in directions.enumerated() {
                for elevation: Float in [0, 0.05, 0.4, .pi / 2] {
                    for inset: Float in [-0.02, 0, 0.01, 0.1] {
                        for (ballsIndex, balls) in ballSets.enumerated() {
                            let input = Input(name: "grid/\(profileIndex)/\(directionIndex)/\(elevation)/\(inset)/\(ballsIndex)",
                                aim: aim, elevation: elevation, inset: inset, obstacles: balls, profile: profile)
                            check(input, oldCounts: &oldCounts, newCounts: &newCounts); cases += 1
                        }
                    }
                }
            }
        }
        // Exact strict-radius boundary and finite section ends, including reversed profiles.
        let short = [CueSection(start: 0, end: 0.02, radius: 0.006),
                     CueSection(start: 0.04, end: 0.07, radius: 0.01)]
        for profile in [short, Array(short.reversed())] {
            let radius = AngleSceneCalculator.ballRadius + profile[0].radius + CueClearance.ballClearance
            for lateral in [radius.nextDown, radius, radius.nextUp, Float(0)] {
                for along: Float in [-0.1, 0, 0.02, 0.04, 0.07, 0.15, 2] {
                    let tipX = -CueClearance.tipOffset
                    let input = Input(name: "finite/tangent/\(lateral)/\(along)", elevation: 0,
                        obstacles: [SCNVector3(tipX - along, y, lateral)], profile: profile)
                    check(input, oldCounts: &oldCounts, newCounts: &newCounts); cases += 1
                }
            }
        }
        let nan = Float.nan, infinity = Float.infinity
        let unusualProfiles: [[CueSection]] = [[],
            [CueSection(start: 0, end: 0.1, radius: nan)],
            [CueSection(start: 0, end: 0.1, radius: -0.2)],
            [CueSection(start: 0, end: 0.1, radius: infinity)],
            [CueSection(start: 0, end: 0.1, radius: -infinity)],
            [CueSection(start: nan, end: infinity, radius: 0.01)],
            [CueSection(start: -infinity, end: nan, radius: 0.01)],
            [CueSection(start: 0, end: 0.1, radius: nan), short[0]],
            [short[0], CueSection(start: 0, end: 0.1, radius: nan)]]
        for (index, profile) in unusualProfiles.enumerated() {
            for balls in [[], [SCNVector3(-0.1, y, 0)], [SCNVector3(nan, y, infinity)], farBalls(y: y)] {
                check(Input(name: "profile-compatibility/\(index)", obstacles: balls, profile: profile),
                      oldCounts: &oldCounts, newCounts: &newCounts); cases += 1
            }
        }
        var special = Input(name: "special", obstacles: [SCNVector3(-0.1, y, 0)], profile: real)
        for value in [nan, infinity, -infinity, -Float.zero] {
            var valueInput = special; valueInput.name = "pivot/\(value)"; valueInput.pivot.x = value
            check(valueInput, oldCounts: &oldCounts, newCounts: &newCounts); cases += 1
            valueInput = special; valueInput.name = "aim/\(value)"; valueInput.aim.z = value
            check(valueInput, oldCounts: &oldCounts, newCounts: &newCounts); cases += 1
            valueInput = special; valueInput.name = "elevation/\(value)"; valueInput.elevation = value
            check(valueInput, oldCounts: &oldCounts, newCounts: &newCounts); cases += 1
            valueInput = special; valueInput.name = "inset/\(value)"; valueInput.inset = value
            check(valueInput, oldCounts: &oldCounts, newCounts: &newCounts); cases += 1
        }
        special.obstacles = []; special.profile = unusualProfiles[1]
        check(special, oldCounts: &oldCounts, newCounts: &newCounts); cases += 1
        try attach("wave7-gap-equivalence-and-counts", ["cases": cases, "loadedSections": real.count,
            "fallbackSections": CueSection.fallback.count, "countSource": "executed instrumented exact test copies; not production counters",
            "oldSectionVisits": oldCounts.sectionVisits, "newSectionVisits": newCounts.sectionVisits,
            "newBoundVisits": newCounts.boundVisits, "newRejectedBalls": newCounts.rejectedBalls])
        XCTAssertGreaterThan(newCounts.boundVisits, 0)
        XCTAssertGreaterThan(newCounts.rejectedBalls, 0)
        XCTAssertLessThan(newCounts.sectionVisits, oldCounts.sectionVisits)
    }

    func testLoadedSceneAccessAndDisplayedCueConsumeIdenticalPoses() throws {
        let scene = AngleTrainingScene()
        scene.configureDailyClearanceRendering(); scene.setupScene()
        scene.setCameraMode(.perspective3D, animated: false)
        let stick = try XCTUnwrap(scene.cueStick)
        XCTAssertNotNil(scene.modelCueStickNode, "Require the actual USDZ-backed scene")
        defer { scene.hideCueStick(); scene.hideAllBalls() }
        let y = scene.surfaceY + AngleSceneCalculator.ballRadius
        var cases = 0, visible = 0, blocked = 0, raised = 0
        for (boardIndex, cue) in [SCNVector3(0, y, 0), SCNVector3(-1.23, y, 0.12),
                                  SCNVector3(0.15, y, -0.59), SCNVector3(0, y, 0)].enumerated() {
            scene.hideAllBalls(); scene.showBall(key: PositionPlayBall.cueKey, scenePosition: cue)
            let obstacles = boardIndex == 3 ? [SCNVector3(-2 * AngleSceneCalculator.ballRadius, y, 0)] : farBalls(y: y)
            for (index, ball) in obstacles.enumerated() { scene.showBall(key: "_\(index + 1)", scenePosition: ball) }
            for aim in [SCNVector3(1, 0, 0), SCNVector3(0.6, 0, 0.8)] {
                for fixed: Float? in [nil, 0.1, 0.5] {
                    scene.explicitCueElevation = fixed
                    for spin in [(0.0, 0.0), (-0.25, -0.25), (0.25, 0.5)] {
                        let access = try XCTUnwrap(scene.cueStrikeAccess(aim: aim))
                        let reference = frozen(access)
                        XCTAssertEqual(access.isAvailable(spinX: spin.0, spinY: spin.1),
                                       reference.isAvailable(spinX: spin.0, spinY: spin.1))
                        XCTAssertEqual(bits(access.resolvedPose(spinX: spin.0, spinY: spin.1)),
                                       bits(reference.resolvedPose(spinX: spin.0, spinY: spin.1)))
                        let strike = CueStroke.strikePosition(cue: cue, aim: aim, spinX: spin.0, spinY: spin.1)
                        // The scene reconstructs Float offsets from this supplied strike;
                        // freeze those actual input values, not the nominal Double spin.
                        let flat = CueClearance.normalizeFlat(aim), r = AngleSceneCalculator.ballRadius
                        let dx = strike.x - access.cue.x, dz = strike.z - access.cue.z
                        let sx = Double((dx * flat.z - dz * flat.x) / r)
                        let sy = Double((strike.y - access.cue.y) / r)
                        let expected = reference.resolvedPose(spinX: sx, spinY: sy)
                        scene.updateCueStick(cueBallPosition: strike, aimDirection: aim)
                        XCTAssertEqual(scene.cueAccessSnapshot?.geometryKey.map(\.bitPattern), access.geometryKey.map(\.bitPattern))
                        XCTAssertEqual(stick.rootNode.isHidden, expected == nil)
                        if let expected {
                            visible += 1
                            if expected.elevation > CueStick.minElevationRadians { raised += 1 }
                            XCTAssertEqual(vectorBits(stick.rootNode.position), vectorBits(expected.pivot))
                            // Compare through SceneKit's own Euler storage on both sides.
                            let expectedNode = SCNNode()
                            let length = sqrtf(aim.x * aim.x + aim.z * aim.z)
                            expectedNode.eulerAngles = SCNVector3(-expected.elevation,
                                atan2(-aim.x / length, -aim.z / length), 0)
                            XCTAssertEqual(vectorBits(stick.rootNode.eulerAngles), vectorBits(expectedNode.eulerAngles))
                            let follow = CueStroke.clampedFollowThroughPull(cueBallPosition: expected.pivot, aimDirection: aim,
                                obstacleCenters: access.obstacles, elevation: expected.elevation, tipInset: expected.inset,
                                surfaceY: access.surfaceY, profile: access.profile)
                            let oldFollow = ForwardGapWave7Reference.clampedFollowThroughPull(cueBallPosition: expected.pivot, aimDirection: aim,
                                obstacleCenters: access.obstacles, elevation: expected.elevation, tipInset: expected.inset,
                                surfaceY: access.surfaceY, profile: access.profile)
                            XCTAssertEqual(follow.bitPattern, oldFollow.bitPattern)
                        } else { blocked += 1 }
                        cases += 1
                    }
                }
            }
        }
        try attach("wave7-real-scene-access", ["cases": cases, "visible": visible, "blocked": blocked,
            "raised": raised, "loadedSections": stick.clearanceProfile.count,
            "consumer": "real scene.cueStrikeAccess / scene.updateCueStick / CueStroke.clampedFollowThroughPull",
            "boundary": "No OS gesture, render image, FPS, GPU or thermal acceptance"])
        XCTAssertEqual(cases, 72)
        XCTAssertGreaterThan(visible, 0); XCTAssertGreaterThan(raised, 0)
    }

    private struct BenchmarkInput { let name: String; let access: CueStrikeAccess; let spinX: Double; let spinY: Double }
    private struct OldBenchmarkInput { let access: FrozenCueStrikeAccessWave7; let spinX: Double; let spinY: Double }
    @inline(never)
    private func benchmarkCurrent(_ inputs: [BenchmarkInput], repeats: Int) -> UInt64 {
        var checksum: UInt64 = 1469598103934665603
        for _ in 0..<repeats {
            for input in inputs {
                for word in bits(input.access.resolvedPose(spinX: input.spinX, spinY: input.spinY)) ?? [UInt32.max] {
                    checksum = (checksum &* 1099511628211) ^ UInt64(word)
                }
            }
        }
        return checksum
    }
    @inline(never)
    private func benchmarkOld(_ inputs: [OldBenchmarkInput], repeats: Int) -> UInt64 {
        var checksum: UInt64 = 1469598103934665603
        for _ in 0..<repeats {
            for input in inputs {
                for word in bits(input.access.resolvedPose(spinX: input.spinX, spinY: input.spinY)) ?? [UInt32.max] {
                    checksum = (checksum &* 1099511628211) ^ UInt64(word)
                }
            }
        }
        return checksum
    }
    func testAccessThirtyInterleavedTimingPairsRecordBothOrdersWithoutSpeedThreshold() throws {
        let real = try loadedProfile(), y: Float = 0.8 + AngleSceneCalculator.ballRadius
        let far = farBalls(y: y)
        func input(_ name: String, profile: [CueSection], cue: SCNVector3? = nil,
                   balls: [SCNVector3], spinY: Double = 0) -> BenchmarkInput {
            BenchmarkInput(name: name, access: CueStrikeAccess(cue: cue ?? SCNVector3(0, y, 0), aim: SCNVector3(1, 0, 0),
                obstacles: balls, surfaceY: 0.8, profile: profile), spinX: 0, spinY: spinY)
        }
        let inputs = [input("loaded-empty", profile: real, balls: []),
                      input("loaded-far-15", profile: real, balls: far),
                      input("fallback-far-15", profile: CueSection.fallback, balls: far),
                      input("loaded-rear-touching", profile: real, balls: [SCNVector3(-2 * AngleSceneCalculator.ballRadius, y, 0)], spinY: 0.5),
                      input("loaded-near-rail", profile: real, cue: SCNVector3(-1.23, y, 0), balls: far, spinY: -0.25),
                      input("loaded-mixed", profile: real, balls: Array(far.prefix(14)) + [SCNVector3(0.15, y, 0)])]
        let oldInputs = inputs.map { OldBenchmarkInput(access: frozen($0.access), spinX: $0.spinX, spinY: $0.spinY) }
        let warmOld = benchmarkOld(oldInputs, repeats: 2), warmNew = benchmarkCurrent(inputs, repeats: 2)
        XCTAssertEqual(warmNew, warmOld)
        var rows: [[String: Any]] = [], equalChecksums = true
        let repeats = 4
        func timed(_ work: () -> UInt64) -> (UInt64, UInt64) {
            let start = DispatchTime.now().uptimeNanoseconds
            let checksum = work()
            return (DispatchTime.now().uptimeNanoseconds - start, checksum)
        }
        for pair in 0..<30 {
            let before: (UInt64, UInt64), after: (UInt64, UInt64)
            if pair.isMultiple(of: 2) {
                before = timed { benchmarkOld(oldInputs, repeats: repeats) }
                after = timed { benchmarkCurrent(inputs, repeats: repeats) }
            } else {
                after = timed { benchmarkCurrent(inputs, repeats: repeats) }
                before = timed { benchmarkOld(oldInputs, repeats: repeats) }
            }
            equalChecksums = equalChecksums && before.1 == after.1
            rows.append(["pair": pair, "order": pair.isMultiple(of: 2) ? "AB" : "BA",
                         "oldNanoseconds": before.0, "newNanoseconds": after.0,
                         "oldChecksum": String(before.1), "newChecksum": String(after.1)])
        }
        try attach("wave7-access-30-pairs", ["pairs": rows, "repeats": repeats, "inputNames": inputs.map(\.name),
            "loadedSections": real.count, "fallbackSections": CueSection.fallback.count,
            "measuredConsumer": "CueStrikeAccess.resolvedPose including full forward-gap bound preparation",
            "oldConsumer": "frozen current pre-Wave7 access + frozen clamp + old gap, test module",
            "newConsumer": "actual production access/clamp/gap, app module",
            "os": ProcessInfo.processInfo.operatingSystemVersionString,
            "boundary": "Local same-process sample; module/inlining differences retained; no frame/thermal claim; no speed threshold"])
        XCTAssertEqual(rows.count, 30); XCTAssertTrue(equalChecksums)
    }
}

/// Frozen pre-Wave7 scalar function and transitive access consumer. Only names and
/// the old clamp's gap callee differ; counters below are separate measured copies.
private enum ForwardGapWave7Reference {
    struct Counts { var sectionVisits = 0; var boundVisits = 0; var rejectedBalls = 0 }
    static var tipOffset: Float { CueClearance.tipOffset }
    static var ballClearance: Float { CueClearance.ballClearance }
    static var followThroughPull: Float { CueStroke.followThroughPull }
    static func normalizeFlat(_ v: SCNVector3) -> SCNVector3 {
        let len = sqrtf(v.x * v.x + v.z * v.z)
        guard len > 1e-6 else { return SCNVector3(1, 0, 0) }
        return SCNVector3(v.x / len, 0, v.z / len)
    }
    static func old(
        cueBallPosition: SCNVector3,
        aimDirection: SCNVector3,
        obstacleCenters: [SCNVector3],
        elevation: Float = 0,
        tipInset: Float = 0,
        profile: [CueSection] = CueSection.fallback
    ) -> Float {
        let aim = normalizeFlat(aimDirection)
        let back = SCNVector3(-aim.x*cosf(elevation),sinf(elevation),-aim.z*cosf(elevation))
        let offset = tipOffset-max(0,min(tipInset,tipOffset-0.0005))
        let tip = SCNVector3(cueBallPosition.x+back.x*offset,
            cueBallPosition.y+back.y*offset,cueBallPosition.z+back.z*offset)
        var best = Float.greatestFiniteMagnitude
        for ball in obstacleCenters {
            let d=SCNVector3(ball.x-tip.x,ball.y-tip.y,ball.z-tip.z)
            let along=d.x*back.x+d.y*back.y+d.z*back.z
            let radialSquared=max(0,d.x*d.x+d.y*d.y+d.z*d.z-along*along)
            for section in profile {
                let radius=AngleSceneCalculator.ballRadius+section.radius+ballClearance
                guard radialSquared < radius*radius else { continue }
                let reach=sqrtf(radius*radius-radialSquared)
                // Sphere inflated by this section's radius intersects the axis
                // on [along-reach, along+reach]. The section translates toward
                // decreasing axial coordinates during follow-through.
                if along-reach > section.end { continue } // behind the finite section; moving away
                best=min(best,max(0,section.start-(along+reach)))
            }
        }
        // Leave 10 micrometres inside the safe side so Float reconstruction in
        // the pose solver cannot classify an exact tangent as penetration.
        return best == .greatestFiniteMagnitude ? best : max(0,best-0.00001)
    }
    static func clampedFollowThroughPull(
        cueBallPosition: SCNVector3,
        aimDirection: SCNVector3,
        obstacleCenters: [SCNVector3],
        elevation: Float = 0,
        tipInset: Float = 0,
        surfaceY: Float = BTTablePhysics.surfaceY,
        profile: [CueSection] = CueSection.fallback
    ) -> Float {
        let gap = old(
            cueBallPosition: cueBallPosition,
            aimDirection: aimDirection,
            obstacleCenters: obstacleCenters, elevation: elevation, tipInset: tipInset, profile: profile
        )
        let ballLimit = gap == .greatestFiniteMagnitude ? followThroughPull : -min(-followThroughPull, gap)
        guard elevation > 1e-5 else { return ballLimit }
        // At positive elevation the tip is the lowest part of the cue. Stop its
        // finite cross-section above the cloth instead of following through it.
        let tipBottomRadius = CueClearance.tipRadius + 0.001
        let clothLimit = (surfaceY + tipBottomRadius + CueClearance.ballClearance - cueBallPosition.y)
            / sinf(elevation) - CueClearance.tipOffset + tipInset
        return min(0, max(ballLimit, clothLimit))
    }
    static func measuredOld(
        cueBallPosition: SCNVector3,
        aimDirection: SCNVector3,
        obstacleCenters: [SCNVector3],
        elevation: Float = 0,
        tipInset: Float = 0,
        profile: [CueSection] = CueSection.fallback,
        stats: inout Counts
    ) -> Float {
        let aim = normalizeFlat(aimDirection)
        let back = SCNVector3(-aim.x*cosf(elevation),sinf(elevation),-aim.z*cosf(elevation))
        let offset = tipOffset-max(0,min(tipInset,tipOffset-0.0005))
        let tip = SCNVector3(cueBallPosition.x+back.x*offset,
            cueBallPosition.y+back.y*offset,cueBallPosition.z+back.z*offset)
        var best = Float.greatestFiniteMagnitude
        for ball in obstacleCenters {
            let d=SCNVector3(ball.x-tip.x,ball.y-tip.y,ball.z-tip.z)
            let along=d.x*back.x+d.y*back.y+d.z*back.z
            let radialSquared=max(0,d.x*d.x+d.y*d.y+d.z*d.z-along*along)
            for section in profile {
                stats.sectionVisits += 1
                let radius=AngleSceneCalculator.ballRadius+section.radius+ballClearance
                guard radialSquared < radius*radius else { continue }
                let reach=sqrtf(radius*radius-radialSquared)
                // Sphere inflated by this section's radius intersects the axis
                // on [along-reach, along+reach]. The section translates toward
                // decreasing axial coordinates during follow-through.
                if along-reach > section.end { continue } // behind the finite section; moving away
                best=min(best,max(0,section.start-(along+reach)))
            }
        }
        // Leave 10 micrometres inside the safe side so Float reconstruction in
        // the pose solver cannot classify an exact tangent as penetration.
        return best == .greatestFiniteMagnitude ? best : max(0,best-0.00001)
    }
    static func measuredNew(
        cueBallPosition: SCNVector3,
        aimDirection: SCNVector3,
        obstacleCenters: [SCNVector3],
        elevation: Float = 0,
        tipInset: Float = 0,
        profile: [CueSection] = CueSection.fallback,
        stats: inout Counts
    ) -> Float {
        guard !obstacleCenters.isEmpty else { return .greatestFiniteMagnitude }
        let aim = normalizeFlat(aimDirection)
        let back = SCNVector3(-aim.x*cosf(elevation),sinf(elevation),-aim.z*cosf(elevation))
        let offset = tipOffset-max(0,min(tipInset,tipOffset-0.0005))
        let tip = SCNVector3(cueBallPosition.x+back.x*offset,
            cueBallPosition.y+back.y*offset,cueBallPosition.z+back.z*offset)
        // A sphere outside every section's inflated radius cannot reach the cue axis.
        // Square each original radius expression first; negative/NaN radii retain
        // the original per-section strict comparison semantics.
        var maximumRadiusSquared = -Float.infinity
        for section in profile {
            stats.boundVisits += 1
            let radius = AngleSceneCalculator.ballRadius+section.radius+ballClearance
            let squared = radius*radius
            if maximumRadiusSquared < squared { maximumRadiusSquared = squared }
        }
        var best = Float.greatestFiniteMagnitude
        for ball in obstacleCenters {
            let d=SCNVector3(ball.x-tip.x,ball.y-tip.y,ball.z-tip.z)
            let along=d.x*back.x+d.y*back.y+d.z*back.z
            let radialSquared=max(0,d.x*d.x+d.y*d.y+d.z*d.z-along*along)
            guard radialSquared < maximumRadiusSquared else { stats.rejectedBalls += 1; continue }
            for section in profile {
                stats.sectionVisits += 1
                let radius=AngleSceneCalculator.ballRadius+section.radius+ballClearance
                guard radialSquared < radius*radius else { continue }
                let reach=sqrtf(radius*radius-radialSquared)
                // Sphere inflated by this section's radius intersects the axis
                // on [along-reach, along+reach]. The section translates toward
                // decreasing axial coordinates during follow-through.
                if along-reach > section.end { continue } // behind the finite section; moving away
                best=min(best,max(0,section.start-(along+reach)))
            }
        }
        // Leave 10 micrometres inside the safe side so Float reconstruction in
        // the pose solver cannot classify an exact tangent as penetration.
        return best == .greatestFiniteMagnitude ? best : max(0,best-0.00001)
    }
}

private struct FrozenCueStrikeAccessWave7 {
    static let maximumElevation: Float = .pi / 6
    /// Explicit surface gap, additional to the measured mesh envelope. 0.5 mm
    /// avoids contact/z-fighting without adding the old 2 mm ball-obstacle margin.
    static let railSurfaceGap: Float = 0.0005
    static let unavailableMessage = "当前打点受库边或球遮挡，请调整打点或方向"
    let cue: SCNVector3
    let aim: SCNVector3
    let obstacles: [SCNVector3]
    let surfaceY: Float
    var profile: [CueSection] = CueSection.fallback
    /// Opt-in fixed angle. Nil preserves legacy automatic elevation.
    var fixedElevation: Float? = nil

    var geometryKey: [Float] {
        [cue.x,cue.y,cue.z,aim.x,aim.y,aim.z,surfaceY] + obstacles.flatMap { [$0.x,$0.y,$0.z] }
            + (fixedElevation.map { [$0] + profile.flatMap { [$0.start,$0.end,$0.radius] } } ?? [])
    }

    struct Pose {
        let pivot: SCNVector3
        let elevation: Float
        let inset: Float
        let contact: SCNVector3
    }

    /// a/b are offsets in the cue-normal plane, matching CueBallStrike. The
    /// common sphere normal rotates with the cue; the pole is NOT the contact.
    func pose(spinX: Double, spinY: Double, elevation: Float) -> Pose {
        let flat=CueClearance.normalizeFlat(aim)
        let r=AngleSceneCalculator.ballRadius, rho=CuePhysics.tipCurvatureRadius
        let point=CueBallStrike.contactCoordinates(spinX:Float(spinX),spinY:Float(spinY),elevation:elevation)
        let back=SCNVector3(-flat.x*cosf(elevation),sinf(elevation),-flat.z*cosf(elevation))
        let normal=SCNVector3(-flat.x*point.back+flat.z*point.side,point.up,-flat.z*point.back-flat.x*point.side)
        let contact=SCNVector3(cue.x+r*normal.x,cue.y+r*normal.y,cue.z+r*normal.z)
        let pole=SCNVector3(cue.x+(r+rho)*normal.x-rho*back.x,
            cue.y+(r+rho)*normal.y-rho*back.y,cue.z+(r+rho)*normal.z-rho*back.z)
        // A 0.1mm axial standoff avoids z-fighting at the ideal tangent. Inset is
        // zero: the full spherical contact translation is already in the pivot.
        let offset=CueClearance.tipOffset-0.0001
        return Pose(pivot:SCNVector3(pole.x-back.x*offset,pole.y-back.y*offset,pole.z-back.z*offset),
            elevation:elevation,inset:0,contact:contact)
    }

    func isAvailable(spinX: Double, spinY: Double) -> Bool {
        availablePose(spinX: spinX, spinY: spinY) != nil
    }

    /// Preserve the coarse availability search and carry its already checked pose
    /// into resolution. This value lives only for the current immutable input.
    private func availablePose(spinX: Double, spinY: Double) -> Pose? {
        guard spinX.isFinite, spinY.isFinite,
              spinX*spinX+spinY*spinY <= Double(CuePhysics.miscueLimitFraction*CuePhysics.miscueLimitFraction)+1e-6 else { return nil }
        // Contact must lie on the finite crown, not beyond its rim.
        guard Float(spinX*spinX+spinY*spinY) <= powf(CuePhysics.tipContactRadius/CuePhysics.tipCurvatureRadius,2) else { return nil }
        if let fixedElevation {
            guard fixedElevation.isFinite, (0...Float.pi/2).contains(fixedElevation) else { return nil }
            let fixed = pose(spinX:spinX,spinY:spinY,elevation:fixedElevation)
            return clears(fixed) ? fixed : nil
        }
        let minimum = pose(spinX:spinX,spinY:spinY,elevation:CueStick.minElevationRadians)
        if clears(minimum) { return minimum }
        let maximum = pose(spinX:spinX,spinY:spinY,elevation:Self.maximumElevation)
        if clears(maximum) { return maximum }
        for i in 1..<16 {
            let angle=CueStick.minElevationRadians+(Self.maximumElevation-CueStick.minElevationRadians)*Float(i)/16
            let candidate = pose(spinX:spinX,spinY:spinY,elevation:angle)
            if clears(candidate) { return candidate }
        }
        return nil
    }

    /// Continuous sweep of finite cue sections, from follow-through to backswing.
    /// Rail solids use the table's measured top / inner-boundary contract. The
    /// half-space beyond each rail is conservative at pocket openings.
    func clears(_ pose: Pose) -> Bool {
        let flat=CueClearance.normalizeFlat(aim)
        let back=SCNVector3(-flat.x*cosf(pose.elevation),sinf(pose.elevation),-flat.z*cosf(pose.elevation))
        let follow=ForwardGapWave7Reference.clampedFollowThroughPull(cueBallPosition:pose.pivot,aimDirection:aim,
            obstacleCenters:obstacles,elevation:pose.elevation,tipInset:pose.inset,surfaceY:surfaceY,profile:profile)
        // At larger pulls the section moves upward; extending the upper endpoint
        // indefinitely also covers every speed and withdrawal without a speed cap.
        let tip=SCNVector3(pose.pivot.x+back.x*(CueClearance.tipOffset-pose.inset),
            pose.pivot.y+back.y*(CueClearance.tipOffset-pose.inset),pose.pivot.z+back.z*(CueClearance.tipOffset-pose.inset))
        let rails: [(Float,Float)] = [(AngleSceneCalculator.innerLength/2-tip.x,-back.x),
            (AngleSceneCalculator.innerLength/2+tip.x,back.x),
            (AngleSceneCalculator.innerWidth/2-tip.z,-back.z),
            (AngleSceneCalculator.innerWidth/2+tip.z,back.z)]
        for section in profile {
            let start=section.start+follow
            let end=fixedElevation == nil ? Float.infinity : section.end+CueStroke.maximumPullBack
            func clamp(_ t:Float)->Float { min(end,max(start,t)) }
            let radius=section.radius+Self.railSurfaceGap
            if tip.y+back.y*start-radius < surfaceY { return false }
            for (gap,inward) in rails {
                let h=tip.y-surfaceY-BTTablePhysics.cushionHeight
                if h+back.y*start >= radius { continue }
                // Squared distance to the solid quadrant. Its minimum on an
                // axis ray occurs at an endpoint, a boundary crossing, or the
                // corner's perpendicular projection. No frame sampling needed.
                func distance(_ t: Float) -> Float {
                    hypotf(max(0,gap+inward*t),max(0,h+back.y*t))
                }
                var nearest=distance(start)
                if abs(inward)>1e-7 { nearest=min(nearest,distance(clamp(-gap/inward))) }
                if back.y != 0 { nearest=min(nearest,distance(clamp(-h/back.y))) }
                let denominator=inward*inward+back.y*back.y
                if denominator != 0 { nearest=min(nearest,distance(clamp(-(gap*inward+h*back.y)/denominator))) }
                if nearest < radius { return false }
            }
            for ball in obstacles {
                if tip.y+back.y*start-section.radius-CueClearance.ballClearance >= ball.y+AngleSceneCalculator.ballRadius { continue }
                let delta=SCNVector3(ball.x-tip.x,ball.y-tip.y,ball.z-tip.z)
                let t=clamp(delta.x*back.x+delta.y*back.y+delta.z*back.z)
                let dx=delta.x-back.x*t,dy=delta.y-back.y*t,dz=delta.z-back.z*t
                if sqrtf(dx*dx+dy*dy+dz*dz) < section.radius+CueClearance.ballClearance+AngleSceneCalculator.ballRadius { return false }
            }
        }
        return true
    }

    func resolvedPose(spinX: Double, spinY: Double) -> Pose? {
        guard let available = availablePose(spinX:spinX,spinY:spinY) else { return nil }
        if fixedElevation != nil || available.elevation == CueStick.minElevationRadians { return available }
        // The coarse search already proved that the minimum does not clear.
        var low=CueStick.minElevationRadians
        // Find the first feasible bracket, not just feasibility at the 30° cap.
        for i in 1...32 {
            var high=CueStick.minElevationRadians+(Self.maximumElevation-CueStick.minElevationRadians)*Float(i)/32
            if clears(pose(spinX:spinX,spinY:spinY,elevation:high)) {
                for _ in 0..<16 {
                    let middle=(low+high)/2
                    if clears(pose(spinX:spinX,spinY:spinY,elevation:middle)) { high=middle } else { low=middle }
                }
                return pose(spinX:spinX,spinY:spinY,elevation:high)
            }
            low=high
        }
        return nil
    }

    /// Automatic correction balances displacement on the spin disc and elevation,
    /// each normalized by its usable range. Explicit valid user points are never
    /// changed. Drag/nudge clamping continues to use the nearest feasible boundary.
    func automaticPoint(spinX: Double, spinY: Double, allowSideAdjustment: Bool = true) -> (x: Double, y: Double)? {
        if isAvailable(spinX:spinX,spinY:spinY) { return (spinX,spinY) }
        guard let nearest=constrained(spinX:spinX,spinY:spinY,allowSideAdjustment:allowSideAdjustment) else { return nil }
        if fixedElevation != nil { return nearest }
        let limit=Double(CuePhysics.miscueLimitFraction)
        let edge=sqrt(max(0,limit*limit-nearest.x*nearest.x))
        var best=nearest, bestScore=Double.infinity
        func consider(_ y: Double) {
            guard y >= nearest.y, y <= edge,
                  let pose=resolvedPose(spinX:nearest.x,spinY:y) else { return }
            let score=(pow(nearest.x-spinX,2)+pow(y-spinY,2))/(limit*limit)
                + pow(Double(pose.elevation/Self.maximumElevation),2)
            if score < bestScore { best=(nearest.x,y);bestScore=score }
        }
        for i in 0...24 { consider(nearest.y+(edge-nearest.y)*Double(i)/24) }
        var step=(edge-nearest.y)/24
        for _ in 0..<8 {
            let center=best.y
            consider(center-step/2);consider(center+step/2);step /= 2
        }
        return best
    }

    /// Keep valid selections; otherwise find the nearest feasible point on the disc.
    /// Column-only projection is reserved for the mask and locked-side-spin controls.
    func constrained(spinX: Double, spinY: Double, allowSideAdjustment: Bool = true) -> (x: Double, y: Double)? {
        if isAvailable(spinX:spinX,spinY:spinY) { return (spinX,spinY) }
        guard spinX.isFinite, spinY.isFinite else { return nil }
        if fixedElevation != nil { return fixedPoint(spinX:spinX,spinY:spinY,allowSideAdjustment:allowSideAdjustment) }
        let limit = Double(CuePhysics.miscueLimitFraction)
        func column(_ x: Double) -> (x: Double, y: Double)? {
            guard abs(x) <= limit else { return nil }
            let edge = sqrt(max(0,limit*limit-x*x))
            let requested = max(-edge,min(edge,spinY))
            if isAvailable(spinX:x,spinY:requested) { return (x,requested) }
            guard isAvailable(spinX:x,spinY:edge) else { return nil }
            var low = requested, high = edge
            for _ in 0..<22 {
                let middle = (low+high)/2
                if isAvailable(spinX:x,spinY:middle) { high=middle } else { low=middle }
            }
            // A small interior reserve avoids Float reconstruction flipping the
            // boundary back to invalid (0.01mm of ball-surface displacement).
            return (x,min(edge,high+0.00035))
        }
        guard allowSideAdjustment else { return column(spinX) }
        // Preserve the chosen side spin when its column has a solution. Search
        // other columns only when that entire column is obstructed.
        if let sameSide=column(spinX) { return sameSide }
        var best: (x:Double,y:Double)?
        func score(_ point: (x: Double, y: Double)) -> Double {
            pow(point.x-spinX,2)+pow(point.y-spinY,2)
        }
        func consider(_ x: Double) {
            guard let point = column(x) else { return }
            if best == nil || score(point) < score(best!) { best=point }
        }
        // Search all columns, then refine locally. A blocked side-spin column
        // must not be mistaken for an entirely blocked spin disc.
        for i in 0...128 { consider(-limit+2*limit*Double(i)/128) }
        var step = 2*limit/128
        for _ in 0..<8 {
            guard let center = best?.x else { break }
            consider(center-step/2); consider(center+step/2)
            step /= 2
        }
        return best
    }

    private func fixedPoint(spinX:Double,spinY:Double,allowSideAdjustment:Bool)->(x:Double,y:Double)? {
        let limit=Double(CuePhysics.miscueLimitFraction)
        var best:(x:Double,y:Double)?,distance=Double.infinity
        func consider(_ x:Double,_ y:Double) {
            let d=pow(x-spinX,2)+pow(y-spinY,2)
            guard d<distance,isAvailable(spinX:x,spinY:y) else { return }
            best=(x,y);distance=d
        }
        if allowSideAdjustment {
            for row in 0...32 { for column in 0...32 {
                consider(-limit+2*limit*Double(column)/32,-limit+2*limit*Double(row)/32)
            } }
        } else {
            for row in 0...64 { consider(spinX,-limit+2*limit*Double(row)/64) }
        }
        var step=limit/16
        for _ in 0..<10 {
            guard let center=best else { return nil }
            for dy in -1...1 { for dx in (allowSideAdjustment ? -1 : 0)...(allowSideAdjustment ? 1 : 0) {
                consider(center.x+Double(dx)*step,center.y+Double(dy)*step)
            } }
            step /= 2
        }
        return best
    }

}

// Wave16: query-local profile radius bound reuse. Complete pre-change oracle follows.
// Source SHA d688bff5d0f0a4d4eca670a8c98115e609699d3f6aa6f1861cb043637356fa3f.
@MainActor
final class CueProfileBoundReuseWave16Tests: XCTestCase {
    private typealias Point = (x: Double, y: Double)

    private func frozen(_ access: CueStrikeAccess) -> FrozenCueStrikeAccessWave16 {
        FrozenCueStrikeAccessWave16(cue: access.cue, aim: access.aim,
            obstacles: access.obstacles, surfaceY: access.surfaceY,
            profile: access.profile, fixedElevation: access.fixedElevation)
    }

    // Exact original AngleTrainingScene.correctedCueSpin control flow after access lookup.
    private func oldCorrection(_ access: FrozenCueStrikeAccessWave16,
                               x: Double, y: Double, allowsSide: Bool = true) -> Point? {
        guard !access.isAvailable(spinX: x, spinY: y) else { return nil }
        return access.automaticPoint(spinX: x, spinY: y, allowSideAdjustment: allowsSide)
    }

    private func words(_ point: Point?) -> [UInt64]? {
        point.map { [$0.x.bitPattern, $0.y.bitPattern] }
    }
    private func words(_ vector: SCNVector3) -> [UInt32] {
        [vector.x.bitPattern, vector.y.bitPattern, vector.z.bitPattern]
    }
    private func poseWords(_ pose: CueStrikeAccess.Pose?) -> [UInt32]? {
        pose.map { words($0.pivot) + [$0.elevation.bitPattern, $0.inset.bitPattern] + words($0.contact) }
    }
    private func oldPoseWords(_ pose: FrozenCueStrikeAccessWave16.Pose?) -> [UInt32]? {
        pose.map { words($0.pivot) + [$0.elevation.bitPattern, $0.inset.bitPattern] + words($0.contact) }
    }
    private func matrixWords(_ m: SCNMatrix4) -> [UInt32] {
        [m.m11,m.m12,m.m13,m.m14,m.m21,m.m22,m.m23,m.m24,
         m.m31,m.m32,m.m33,m.m34,m.m41,m.m42,m.m43,m.m44].map(\.bitPattern)
    }
    private func pointRecord(_ point: Point?) -> Any {
        guard let bits = words(point) else { return NSNull() }
        return bits.map { String($0, radix: 16) }
    }
    private func attach(_ name: String, _ object: [String: Any]) throws {
        let data = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .prettyPrinted])
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }


    private func originalBound(_ profile: [CueSection]) -> Float {
        var maximumRadiusSquared = -Float.infinity
        for section in profile {
            let radius = AngleSceneCalculator.ballRadius + section.radius + CueClearance.ballClearance
            let squared = radius * radius
            if maximumRadiusSquared < squared { maximumRadiusSquared = squared }
        }
        return maximumRadiusSquared
    }

    func testQueryLocalBoundAndCompleteOldLeafChainRemainBitExact() throws {
        let model = try XCTUnwrap(TableModelLoader.loadTable())
        let modelCue = try XCTUnwrap(model.cueStickNode, "Require actual USDZ; never substitute fallback")
        let loaded = CueStick(modelCueStickNode: modelCue).clearanceProfile
        XCTAssertFalse(loaded.isEmpty)
        let r = AngleSceneCalculator.ballRadius, surface: Float = 0.8
        let cancelledRadius = -r - CueClearance.ballClearance
        let profiles: [(String, [CueSection])] = [
            ("fallback", CueSection.fallback), ("actual-usdz", loaded), ("empty", []),
            ("negative", [.init(start: 0, end: 1.2, radius: -0.08)]),
            ("all-nan", [.init(start: 0, end: 0.3, radius: .nan)]),
            ("mixed-nan", [.init(start: 0, end: 0.3, radius: .nan), .init(start: 0.3, end: 1.2, radius: 0.01)]),
            ("infinities", [.init(start: 0, end: 0.3, radius: -.infinity), .init(start: 0.3, end: 1.2, radius: .infinity)]),
            ("signed-zero", [.init(start: -0.0, end: 0.3, radius: -0.0), .init(start: 0.3, end: 1.2, radius: 0.0)]),
            ("cancellation-neighbors", [.init(start: 0, end: 0.3, radius: cancelledRadius.nextDown),
                .init(start: 0.3, end: 0.6, radius: cancelledRadius), .init(start: 0.6, end: 1.2, radius: cancelledRadius.nextUp)])
        ]
        let aim = SCNVector3(1,0,0), cue = SCNVector3(0, surface + r, 0)
        let obstacles = [SCNVector3(cue.x + 0.1, cue.y, cue.z), SCNVector3(0.6, cue.y, 0.3)]
        // Fixed source: W13 seq951 ordinary/near fixtures also used by this wave's native screen.
        let xs: [Float] = [-0.9,-0.5,-0.1,0.3,0.7], zs: [Float] = [0.18,0.33,0.48]
        let accessObstacles = zs.flatMap { z in xs.map { SCNVector3($0,cue.y,z) } }
        let nearCue = SCNVector3(-(AngleSceneCalculator.innerLength / 2 - r - 0.08),cue.y,0.1)
        var leafRecords: [[String: Any]] = []
        var accessRecords: [[String: Any]] = []
        for (name, profile) in profiles {
            let base = CueStrikeAccess(cue: cue, aim: aim, obstacles: obstacles, surfaceY: surface, profile: profile)
            let old = frozen(base)
            var prepared: Float? = nil
            let emptyGap = CueClearance.forwardSurfaceGap(cueBallPosition: cue, aimDirection: aim,
                obstacleCenters: [], profile: profile, preparedMaximumRadiusSquared: &prepared)
            XCTAssertEqual(emptyGap.bitPattern, Float.greatestFiniteMagnitude.bitPattern, name)
            XCTAssertNil(prepared, "Empty obstacles must not scan even an exceptional profile: \(name)")
            let emptyPull = CueStroke.clampedFollowThroughPull(cueBallPosition: cue, aimDirection: aim,
                obstacleCenters: [], elevation: 0.1, surfaceY: surface, profile: profile,
                preparedMaximumRadiusSquared: &prepared)
            let oldEmptyPull = FrozenCueStrokeWave16.clampedFollowThroughPull(cueBallPosition: cue,
                aimDirection: aim, obstacleCenters: [], elevation: 0.1, surfaceY: surface, profile: profile)
            XCTAssertEqual(emptyPull.bitPattern, oldEmptyPull.bitPattern, name)
            XCTAssertNil(prepared, "Cloth clamp may run, but empty obstacles must not prepare the radius bound")
            for elevation in [Float(0), Float(0.1), Float(0.5)] {
                let pose = old.pose(spinX: 0.1, spinY: -0.2, elevation: elevation)
                let oldGap = FrozenCueClearanceWave16.forwardSurfaceGap(cueBallPosition: pose.pivot,
                    aimDirection: aim, obstacleCenters: obstacles, elevation: elevation, tipInset: pose.inset, profile: profile)
                let actualGap = CueClearance.forwardSurfaceGap(cueBallPosition: pose.pivot,
                    aimDirection: aim, obstacleCenters: obstacles, elevation: elevation, tipInset: pose.inset, profile: profile)
                let oldPull = FrozenCueStrokeWave16.clampedFollowThroughPull(cueBallPosition: pose.pivot,
                    aimDirection: aim, obstacleCenters: obstacles, elevation: elevation, tipInset: pose.inset,
                    surfaceY: surface, profile: profile)
                let actualPull = CueStroke.clampedFollowThroughPull(cueBallPosition: pose.pivot,
                    aimDirection: aim, obstacleCenters: obstacles, elevation: elevation, tipInset: pose.inset,
                    surfaceY: surface, profile: profile)
                let sharedGap = CueClearance.forwardSurfaceGap(cueBallPosition: pose.pivot,
                    aimDirection: aim, obstacleCenters: obstacles, elevation: elevation, tipInset: pose.inset,
                    profile: profile, preparedMaximumRadiusSquared: &prepared)
                let sharedPull = CueStroke.clampedFollowThroughPull(cueBallPosition: pose.pivot,
                    aimDirection: aim, obstacleCenters: obstacles, elevation: elevation, tipInset: pose.inset,
                    surfaceY: surface, profile: profile, preparedMaximumRadiusSquared: &prepared)
                XCTAssertEqual(actualGap.bitPattern, oldGap.bitPattern, "gap \(name)/\(elevation)")
                XCTAssertEqual(actualPull.bitPattern, oldPull.bitPattern, "clamp \(name)/\(elevation)")
                XCTAssertEqual(sharedGap.bitPattern, oldGap.bitPattern, "shared gap \(name)/\(elevation)")
                XCTAssertEqual(sharedPull.bitPattern, oldPull.bitPattern, "shared clamp \(name)/\(elevation)")
                XCTAssertEqual(try XCTUnwrap(prepared).bitPattern, originalBound(profile).bitPattern, name)
                leafRecords.append(["profile": name, "elevationBits": elevation.bitPattern,
                    "boundBits": originalBound(profile).bitPattern, "gapBits": actualGap.bitPattern, "pullBits": actualPull.bitPattern])
            }
            for (label, position, balls, spin, fixed) in [
                ("ordinary", cue, accessObstacles, (0.0, 0.0), Optional<Float>.none),
                ("near-rail-low", nearCue, accessObstacles, (0.0, -0.25), Optional<Float>.none),
                ("empty-obstacles", cue, [], (0.0, 0.0), Optional<Float>.none),
                ("fixed-angle", cue, accessObstacles, (0.1, -0.2), Optional<Float>.some(0.15)),
                ("invalid-spin", cue, accessObstacles, (Double.nan, 0.0), Optional<Float>.none),
                ("invalid-fixed", cue, accessObstacles, (0.0, 0.0), Optional<Float>.some(.infinity))
            ] {
                let access = CueStrikeAccess(cue: position, aim: aim, obstacles: balls,
                    surfaceY: surface, profile: profile, fixedElevation: fixed)
                let reference = frozen(access)
                let oldAvailable = reference.isAvailable(spinX: spin.0, spinY: spin.1)
                let oldPose = reference.resolvedPose(spinX: spin.0, spinY: spin.1)
                let actualPose = access.resolvedPose(spinX: spin.0, spinY: spin.1)
                XCTAssertEqual(access.isAvailable(spinX: spin.0, spinY: spin.1), oldAvailable, "\(name)/\(label)")
                XCTAssertEqual(poseWords(actualPose), oldPoseWords(oldPose), "\(name)/\(label)")
                if label.hasPrefix("invalid") { XCTAssertNil(actualPose); XCTAssertFalse(oldAvailable) }
                accessRecords.append(["profile": name, "case": label, "available": oldAvailable,
                    "poseBits": poseWords(actualPose).map { $0.map { String($0, radix: 16) } } as Any? ?? NSNull()])
            }
        }
        // Same value, separate public queries: profile is mutable and cannot retain the old bound.
        var changing = CueStrikeAccess(cue: nearCue, aim: aim,
            obstacles: accessObstacles, surfaceY: surface, profile: CueSection.fallback)
        var mutationRecords: [[String: Any]] = []
        var mutationResults: [[UInt32]?] = []
        for (name, profile) in [("fallback", CueSection.fallback), ("empty", []),
            ("large", [CueSection(start: 0, end: 1.2, radius: 0.2)]), ("actual-usdz", loaded),
            ("fallback-restored", CueSection.fallback)] {
            changing.profile = profile
            let expected = frozen(changing).resolvedPose(spinX: 0, spinY: -0.25)
            let actual = changing.resolvedPose(spinX: 0, spinY: -0.25)
            XCTAssertEqual(poseWords(actual), oldPoseWords(expected), name)
            XCTAssertEqual(changing.isAvailable(spinX: 0, spinY: -0.25), frozen(changing).isAvailable(spinX: 0, spinY: -0.25), name)
            mutationResults.append(poseWords(actual))
            mutationRecords.append(["profile": name,
                "poseBits": poseWords(actual).map { $0.map { String($0, radix: 16) } } as Any? ?? NSNull()])
        }
        XCTAssertNotEqual(mutationResults[0], mutationResults[1], "Mutation fixture must actually alter the public result")
        XCTAssertEqual(mutationResults[0], mutationResults[4], "Restoring profile restores the exact public result")
        let ordinary = CueStrikeAccess(cue: cue, aim: aim, obstacles: accessObstacles, surfaceY: surface, profile: loaded)
        let ordinaryPose = try XCTUnwrap(ordinary.resolvedPose(spinX: 0, spinY: 0))
        XCTAssertEqual(ordinaryPose.elevation.bitPattern, CueStick.minElevationRadians.bitPattern,
            "Actual-profile ordinary control must be a minimum-angle single pose")
        let near = CueStrikeAccess(cue: nearCue, aim: aim, obstacles: accessObstacles,
            surfaceY: surface, profile: loaded)
        let nearPose = try XCTUnwrap(near.resolvedPose(spinX: 0, spinY: -0.25))
        XCTAssertGreaterThan(nearPose.elevation, CueStick.minElevationRadians,
            "Actual-profile near-rail case must enter multi-pose resolution")
        try attach("wave16-leaf-and-query-bits", ["leaves": leafRecords, "access": accessRecords,
            "profileMutations": mutationRecords, "asset": ModelAssetTrial.identity("TaiQiuZhuo"),
            "ordinaryCueBits": words(cue), "nearCueBits": words(nearCue), "accessObstacleBits": accessObstacles.map(words),
            "profileBits": loaded.map { [$0.start.bitPattern,$0.end.bitPattern,$0.radius.bitPattern] },
            "boundary": "Exact old access + old gap/clamp chain; native instrumentation owns preparation-count evidence; no FPS/thermal claim"])
    }


    private enum WaitFailure: Error { case currentSolveTimedOut }
    private func waitForCurrentSolve(_ vm: PositionPlayViewModel, spin: Point,
                                     aim: SCNVector3, timeout: TimeInterval = 20) async throws -> PositionPlayViewModel.SolvedShot {
        let expectedAim = PositionPlayShotSolver.canvasDirection(fromScene: aim)
        let deadline = ProcessInfo.processInfo.systemUptime + timeout
        while ProcessInfo.processInfo.systemUptime < deadline {
            if !vm.isComputing, let solved = vm.solvedShot,
               solved.shot.spinX.bitPattern == spin.x.bitPattern,
               solved.shot.spinY.bitPattern == spin.y.bitPattern,
               let freeAim = solved.shot.freeAim,
               freeAim.x.bitPattern == expectedAim.x.bitPattern,
               freeAim.y.bitPattern == expectedAim.y.bitPattern,
               solved.prediction.feasible, solved.prediction.hasFinalTableState {
                return solved
            }
            // Yield to the real solver/main-queue delivery; elapsed time is never success.
            try await Task.sleep(nanoseconds: 25_000_000)
        }
        XCTFail("No settled prediction for exact current spin and free aim within \(timeout)s; isComputing=\(vm.isComputing)")
        throw WaitFailure.currentSolveTimedOut
    }

    private func assertDisplayedCue(_ vm: PositionPlayViewModel, spin: Point, aim: SCNVector3) throws {
        let scene = vm.scene, access = try XCTUnwrap(scene.cueStrikeAccess(aim: aim))
        let stick = try XCTUnwrap(scene.cueStick)
        let strike = CueStroke.strikePosition(cue: access.cue, aim: aim, spinX: spin.x, spinY: spin.y)
        // Match the real scene's Float strike reconstruction before querying the old oracle.
        let flat = CueClearance.normalizeFlat(aim), r = AngleSceneCalculator.ballRadius
        let dx = strike.x - access.cue.x, dz = strike.z - access.cue.z
        let sx = Double((dx * flat.z - dz * flat.x) / r)
        let sy = Double((strike.y - access.cue.y) / r)
        let expected = try XCTUnwrap(frozen(access).resolvedPose(spinX: sx, spinY: sy))
        XCTAssertFalse(stick.rootNode.isHidden)
        let expectedNode = SCNNode()
        expectedNode.position = expected.pivot
        let length = sqrtf(aim.x * aim.x + aim.z * aim.z)
        expectedNode.eulerAngles = SCNVector3(-expected.elevation, atan2(-aim.x / length, -aim.z / length), 0)
        XCTAssertEqual(matrixWords(stick.rootNode.transform), matrixWords(expectedNode.transform))
        XCTAssertEqual(scene.cueAccessSnapshot?.geometryKey.map(\.bitPattern), access.geometryKey.map(\.bitPattern))
        let oldPull = FrozenCueStrokeWave16.clampedFollowThroughPull(cueBallPosition: expected.pivot,
            aimDirection: aim, obstacleCenters: access.obstacles, elevation: expected.elevation,
            tipInset: expected.inset, surfaceY: access.surfaceY, profile: access.profile)
        let actualPull = CueStroke.clampedFollowThroughPull(cueBallPosition: expected.pivot,
            aimDirection: aim, obstacleCenters: access.obstacles, elevation: expected.elevation,
            tipInset: expected.inset, surfaceY: access.surfaceY, profile: access.profile)
        XCTAssertEqual(actualPull.bitPattern, oldPull.bitPattern)
    }

    func testDailyCorrectionCommitsExpectedSpinPredictionAndCue() async throws {
        let vm = PositionPlayViewModel(trajectoryWidths: .interactiveTable)
        vm.scene.configureDailyClearanceRendering(asynchronousReflection: true)
        vm.usesAutomaticPocketFallback = true
        vm.usesContinuousTrajectoryPreview = true
        vm.setupScene(loadsDefaultLayout: false)
        vm.cameraMode = .perspective3D
        defer { vm.cancelDailyAttempt(); vm.scene.hideAllBalls() }
        XCTAssertNotNil(vm.scene.modelCueStickNode, "Daily fixture must consume actual USDZ cue")
        XCTAssertNil(vm.scene.correctedCueSpin(aim: SCNVector3(1,0,0), spinX: 0, spinY: -0.5))
        vm.setPreferredAimMode(.free)
        vm.loadBoard(BoardSnapshot(onTable: [
            PositionPlayBall.cueKey: CanvasPoint(x: 0.06 / 2.54, y: 0.25),
            "_1": CanvasPoint(x: 0.6, y: 0.25)
        ]))
        let cue = try XCTUnwrap(vm.scene.allBallNodes[PositionPlayBall.cueKey])
        vm.handleTableTap(world: SCNVector3(cue.position.x + 1, cue.position.y, cue.position.z))
        let aim = try XCTUnwrap(vm.currentPlayerAim)
        let access = try XCTUnwrap(vm.scene.cueStrikeAccess(aim: aim)), old = frozen(access)
        let valid: Point = (0, 0.5)
        XCTAssertTrue(old.isAvailable(spinX: valid.x, spinY: valid.y))
        XCTAssertNil(vm.scene.correctedCueSpin(aim: aim, spinX: valid.x, spinY: valid.y))
        XCTAssertEqual(words(access.automaticPoint(spinX: valid.x, spinY: valid.y)), words(valid))
        XCTAssertEqual(words(access.constrained(spinX: valid.x, spinY: valid.y)), words(valid))
        #if DEBUG
        let requestsBeforeValid = vm.entryTiming["solveRequests", default: 0]
        #endif
        vm.updateSpin(x: valid.x, y: valid.y)
        #if DEBUG
        XCTAssertEqual(vm.entryTiming["solveRequests", default: 0] - requestsBeforeValid, 1,
            "A valid pad sample submits once; scene nil must prevent a correction resubmit")
        #endif
        XCTAssertEqual(words((vm.spinX, vm.spinY)), words(valid))
        let validSolved = try await waitForCurrentSolve(vm, spin: valid, aim: aim)
        XCTAssertTrue(validSolved.shot.isFree)
        try assertDisplayedCue(vm, spin: valid, aim: aim)

        let requested: Point = (0, -0.5)
        XCTAssertFalse(old.isAvailable(spinX: requested.x, spinY: requested.y))
        let expected = try XCTUnwrap(oldCorrection(old, x: requested.x, y: requested.y))
        XCTAssertNotEqual(words(expected), words(requested))
        XCTAssertEqual(words(vm.scene.correctedCueSpin(aim: aim, spinX: requested.x, spinY: requested.y)), words(expected))
        let expectedLocked = oldCorrection(old, x: requested.x, y: requested.y, allowsSide: false)
        XCTAssertEqual(words(vm.scene.correctedCueSpin(aim: aim, spinX: requested.x, spinY: requested.y, locksSideSpin: true)),
            words(expectedLocked))
        vm.updateSpin(x: requested.x, y: requested.y)
        XCTAssertEqual(words((vm.spinX, vm.spinY)), words(expected), "Real daily preview synchronously commits the old correction")
        let solved = try await waitForCurrentSolve(vm, spin: expected, aim: aim)
        XCTAssertEqual(words((solved.shot.spinX, solved.shot.spinY)), words(expected))
        XCTAssertNil(vm.scene.correctedCueSpin(aim: aim, spinX: vm.spinX, spinY: vm.spinY))
        XCTAssertTrue(vm.isFeasible)
        XCTAssertTrue(solved.prediction.hasFinalTableState)
        let currentBoard = vm.currentSnapshot().onTable
        XCTAssertEqual(Set(solved.before.onTable.keys), Set(currentBoard.keys))
        for (key, point) in currentBoard {
            let before = try XCTUnwrap(solved.before.onTable[key])
            XCTAssertEqual([before.x.bitPattern,before.y.bitPattern], [point.x.bitPattern,point.y.bitPattern])
        }
        try assertDisplayedCue(vm, spin: expected, aim: aim)

        try attach("wave16-real-daily-consumers", ["asset": ModelAssetTrial.identity("TaiQiuZhuo"),
            "cue": words(access.cue), "aim": words(aim), "validInput": pointRecord(valid),
            "requested": pointRecord(requested), "oldCorrection": pointRecord(expected),
            "vmSpin": pointRecord((vm.spinX,vm.spinY)), "predictionSpin": pointRecord((solved.shot.spinX,solved.shot.spinY)),
            "cueTransformBits": matrixWords(try XCTUnwrap(vm.scene.cueStick).rootNode.transform),
            "boundary": "Real scene + daily VM preview/solver; no SwiftUI button/gesture, camera image, FPS or thermal claim"])
    }
}

private struct FrozenCueStrikeAccessWave16 {
    static let maximumElevation: Float = .pi / 6
    /// Explicit surface gap, additional to the measured mesh envelope. 0.5 mm
    /// avoids contact/z-fighting without adding the old 2 mm ball-obstacle margin.
    static let railSurfaceGap: Float = 0.0005
    static let unavailableMessage = "当前打点受库边或球遮挡，请调整打点或方向"
    let cue: SCNVector3
    let aim: SCNVector3
    let obstacles: [SCNVector3]
    let surfaceY: Float
    var profile: [CueSection] = CueSection.fallback
    /// Opt-in fixed angle. Nil preserves legacy automatic elevation.
    var fixedElevation: Float? = nil

    var geometryKey: [Float] {
        [cue.x,cue.y,cue.z,aim.x,aim.y,aim.z,surfaceY] + obstacles.flatMap { [$0.x,$0.y,$0.z] }
            + (fixedElevation.map { [$0] + profile.flatMap { [$0.start,$0.end,$0.radius] } } ?? [])
    }

    struct Pose {
        let pivot: SCNVector3
        let elevation: Float
        let inset: Float
        let contact: SCNVector3
    }

    /// a/b are offsets in the cue-normal plane, matching CueBallStrike. The
    /// common sphere normal rotates with the cue; the pole is NOT the contact.
    func pose(spinX: Double, spinY: Double, elevation: Float) -> Pose {
        let flat=FrozenCueClearanceWave16.normalizeFlat(aim)
        let r=AngleSceneCalculator.ballRadius, rho=CuePhysics.tipCurvatureRadius
        let point=CueBallStrike.contactCoordinates(spinX:Float(spinX),spinY:Float(spinY),elevation:elevation)
        let back=SCNVector3(-flat.x*cosf(elevation),sinf(elevation),-flat.z*cosf(elevation))
        let normal=SCNVector3(-flat.x*point.back+flat.z*point.side,point.up,-flat.z*point.back-flat.x*point.side)
        let contact=SCNVector3(cue.x+r*normal.x,cue.y+r*normal.y,cue.z+r*normal.z)
        let pole=SCNVector3(cue.x+(r+rho)*normal.x-rho*back.x,
            cue.y+(r+rho)*normal.y-rho*back.y,cue.z+(r+rho)*normal.z-rho*back.z)
        // A 0.1mm axial standoff avoids z-fighting at the ideal tangent. Inset is
        // zero: the full spherical contact translation is already in the pivot.
        let offset=FrozenCueClearanceWave16.tipOffset-0.0001
        return Pose(pivot:SCNVector3(pole.x-back.x*offset,pole.y-back.y*offset,pole.z-back.z*offset),
            elevation:elevation,inset:0,contact:contact)
    }

    func isAvailable(spinX: Double, spinY: Double) -> Bool {
        availablePose(spinX: spinX, spinY: spinY) != nil
    }

    /// Preserve the coarse availability search and carry its already checked pose
    /// into resolution. This value lives only for the current immutable input.
    private func availablePose(spinX: Double, spinY: Double) -> Pose? {
        guard spinX.isFinite, spinY.isFinite,
              spinX*spinX+spinY*spinY <= Double(CuePhysics.miscueLimitFraction*CuePhysics.miscueLimitFraction)+1e-6 else { return nil }
        // Contact must lie on the finite crown, not beyond its rim.
        guard Float(spinX*spinX+spinY*spinY) <= powf(CuePhysics.tipContactRadius/CuePhysics.tipCurvatureRadius,2) else { return nil }
        if let fixedElevation {
            guard fixedElevation.isFinite, (0...Float.pi/2).contains(fixedElevation) else { return nil }
            let fixed = pose(spinX:spinX,spinY:spinY,elevation:fixedElevation)
            return clears(fixed) ? fixed : nil
        }
        let minimum = pose(spinX:spinX,spinY:spinY,elevation:CueStick.minElevationRadians)
        if clears(minimum) { return minimum }
        let maximum = pose(spinX:spinX,spinY:spinY,elevation:Self.maximumElevation)
        if clears(maximum) { return maximum }
        for i in 1..<16 {
            let angle=CueStick.minElevationRadians+(Self.maximumElevation-CueStick.minElevationRadians)*Float(i)/16
            let candidate = pose(spinX:spinX,spinY:spinY,elevation:angle)
            if clears(candidate) { return candidate }
        }
        return nil
    }

    /// Continuous sweep of finite cue sections, from follow-through to backswing.
    /// Rail solids use the table's measured top / inner-boundary contract. The
    /// half-space beyond each rail is conservative at pocket openings.
    func clears(_ pose: Pose) -> Bool {
        let flat=FrozenCueClearanceWave16.normalizeFlat(aim)
        let back=SCNVector3(-flat.x*cosf(pose.elevation),sinf(pose.elevation),-flat.z*cosf(pose.elevation))
        let follow=FrozenCueStrokeWave16.clampedFollowThroughPull(cueBallPosition:pose.pivot,aimDirection:aim,
            obstacleCenters:obstacles,elevation:pose.elevation,tipInset:pose.inset,surfaceY:surfaceY,profile:profile)
        // At larger pulls the section moves upward; extending the upper endpoint
        // indefinitely also covers every speed and withdrawal without a speed cap.
        let tip=SCNVector3(pose.pivot.x+back.x*(FrozenCueClearanceWave16.tipOffset-pose.inset),
            pose.pivot.y+back.y*(FrozenCueClearanceWave16.tipOffset-pose.inset),pose.pivot.z+back.z*(FrozenCueClearanceWave16.tipOffset-pose.inset))
        let rails: [(Float,Float)] = [(AngleSceneCalculator.innerLength/2-tip.x,-back.x),
            (AngleSceneCalculator.innerLength/2+tip.x,back.x),
            (AngleSceneCalculator.innerWidth/2-tip.z,-back.z),
            (AngleSceneCalculator.innerWidth/2+tip.z,back.z)]
        for section in profile {
            let start=section.start+follow
            let end=fixedElevation == nil ? Float.infinity : section.end+CueStroke.maximumPullBack
            func clamp(_ t:Float)->Float { min(end,max(start,t)) }
            let radius=section.radius+Self.railSurfaceGap
            if tip.y+back.y*start-radius < surfaceY { return false }
            for (gap,inward) in rails {
                let h=tip.y-surfaceY-BTTablePhysics.cushionHeight
                if h+back.y*start >= radius { continue }
                // Squared distance to the solid quadrant. Its minimum on an
                // axis ray occurs at an endpoint, a boundary crossing, or the
                // corner's perpendicular projection. No frame sampling needed.
                func distance(_ t: Float) -> Float {
                    hypotf(max(0,gap+inward*t),max(0,h+back.y*t))
                }
                var nearest=distance(start)
                if abs(inward)>1e-7 { nearest=min(nearest,distance(clamp(-gap/inward))) }
                if back.y != 0 { nearest=min(nearest,distance(clamp(-h/back.y))) }
                let denominator=inward*inward+back.y*back.y
                if denominator != 0 { nearest=min(nearest,distance(clamp(-(gap*inward+h*back.y)/denominator))) }
                if nearest < radius { return false }
            }
            for ball in obstacles {
                if tip.y+back.y*start-section.radius-FrozenCueClearanceWave16.ballClearance >= ball.y+AngleSceneCalculator.ballRadius { continue }
                let delta=SCNVector3(ball.x-tip.x,ball.y-tip.y,ball.z-tip.z)
                let t=clamp(delta.x*back.x+delta.y*back.y+delta.z*back.z)
                let dx=delta.x-back.x*t,dy=delta.y-back.y*t,dz=delta.z-back.z*t
                if sqrtf(dx*dx+dy*dy+dz*dz) < section.radius+FrozenCueClearanceWave16.ballClearance+AngleSceneCalculator.ballRadius { return false }
            }
        }
        return true
    }

    func resolvedPose(spinX: Double, spinY: Double) -> Pose? {
        guard let available = availablePose(spinX:spinX,spinY:spinY) else { return nil }
        if fixedElevation != nil || available.elevation == CueStick.minElevationRadians { return available }
        // The coarse search already proved that the minimum does not clear.
        var low=CueStick.minElevationRadians
        // Find the first feasible bracket, not just feasibility at the 30° cap.
        for i in 1...32 {
            var high=CueStick.minElevationRadians+(Self.maximumElevation-CueStick.minElevationRadians)*Float(i)/32
            if clears(pose(spinX:spinX,spinY:spinY,elevation:high)) {
                for _ in 0..<16 {
                    let middle=(low+high)/2
                    if clears(pose(spinX:spinX,spinY:spinY,elevation:middle)) { high=middle } else { low=middle }
                }
                return pose(spinX:spinX,spinY:spinY,elevation:high)
            }
            low=high
        }
        return nil
    }

    /// Automatic correction balances displacement on the spin disc and elevation,
    /// each normalized by its usable range. Explicit valid user points are never
    /// changed. Drag/nudge clamping continues to use the nearest feasible boundary.
    func automaticPoint(spinX: Double, spinY: Double, allowSideAdjustment: Bool = true) -> (x: Double, y: Double)? {
        if isAvailable(spinX:spinX,spinY:spinY) { return (spinX,spinY) }
        guard let nearest=constrained(spinX:spinX,spinY:spinY,allowSideAdjustment:allowSideAdjustment) else { return nil }
        if fixedElevation != nil { return nearest }
        let limit=Double(CuePhysics.miscueLimitFraction)
        let edge=sqrt(max(0,limit*limit-nearest.x*nearest.x))
        var best=nearest, bestScore=Double.infinity
        func consider(_ y: Double) {
            guard y >= nearest.y, y <= edge,
                  let pose=resolvedPose(spinX:nearest.x,spinY:y) else { return }
            let score=(pow(nearest.x-spinX,2)+pow(y-spinY,2))/(limit*limit)
                + pow(Double(pose.elevation/Self.maximumElevation),2)
            if score < bestScore { best=(nearest.x,y);bestScore=score }
        }
        for i in 0...24 { consider(nearest.y+(edge-nearest.y)*Double(i)/24) }
        var step=(edge-nearest.y)/24
        for _ in 0..<8 {
            let center=best.y
            consider(center-step/2);consider(center+step/2);step /= 2
        }
        return best
    }

    /// Keep valid selections; otherwise find the nearest feasible point on the disc.
    /// Column-only projection is reserved for the mask and locked-side-spin controls.
    func constrained(spinX: Double, spinY: Double, allowSideAdjustment: Bool = true) -> (x: Double, y: Double)? {
        if isAvailable(spinX:spinX,spinY:spinY) { return (spinX,spinY) }
        guard spinX.isFinite, spinY.isFinite else { return nil }
        if fixedElevation != nil { return fixedPoint(spinX:spinX,spinY:spinY,allowSideAdjustment:allowSideAdjustment) }
        let limit = Double(CuePhysics.miscueLimitFraction)
        func column(_ x: Double) -> (x: Double, y: Double)? {
            guard abs(x) <= limit else { return nil }
            let edge = sqrt(max(0,limit*limit-x*x))
            let requested = max(-edge,min(edge,spinY))
            if isAvailable(spinX:x,spinY:requested) { return (x,requested) }
            guard isAvailable(spinX:x,spinY:edge) else { return nil }
            var low = requested, high = edge
            for _ in 0..<22 {
                let middle = (low+high)/2
                if isAvailable(spinX:x,spinY:middle) { high=middle } else { low=middle }
            }
            // A small interior reserve avoids Float reconstruction flipping the
            // boundary back to invalid (0.01mm of ball-surface displacement).
            return (x,min(edge,high+0.00035))
        }
        guard allowSideAdjustment else { return column(spinX) }
        // Preserve the chosen side spin when its column has a solution. Search
        // other columns only when that entire column is obstructed.
        if let sameSide=column(spinX) { return sameSide }
        var best: (x:Double,y:Double)?
        func score(_ point: (x: Double, y: Double)) -> Double {
            pow(point.x-spinX,2)+pow(point.y-spinY,2)
        }
        func consider(_ x: Double) {
            guard let point = column(x) else { return }
            if best == nil || score(point) < score(best!) { best=point }
        }
        // Search all columns, then refine locally. A blocked side-spin column
        // must not be mistaken for an entirely blocked spin disc.
        for i in 0...128 { consider(-limit+2*limit*Double(i)/128) }
        var step = 2*limit/128
        for _ in 0..<8 {
            guard let center = best?.x else { break }
            consider(center-step/2); consider(center+step/2)
            step /= 2
        }
        return best
    }

    private func fixedPoint(spinX:Double,spinY:Double,allowSideAdjustment:Bool)->(x:Double,y:Double)? {
        let limit=Double(CuePhysics.miscueLimitFraction)
        var best:(x:Double,y:Double)?,distance=Double.infinity
        func consider(_ x:Double,_ y:Double) {
            let d=pow(x-spinX,2)+pow(y-spinY,2)
            guard d<distance,isAvailable(spinX:x,spinY:y) else { return }
            best=(x,y);distance=d
        }
        if allowSideAdjustment {
            for row in 0...32 { for column in 0...32 {
                consider(-limit+2*limit*Double(column)/32,-limit+2*limit*Double(row)/32)
            } }
        } else {
            for row in 0...64 { consider(spinX,-limit+2*limit*Double(row)/64) }
        }
        var step=limit/16
        for _ in 0..<10 {
            guard let center=best else { return nil }
            for dy in -1...1 { for dx in (allowSideAdjustment ? -1 : 0)...(allowSideAdjustment ? 1 : 0) {
                consider(center.x+Double(dx)*step,center.y+Double(dy)*step)
            } }
            step /= 2
        }
        return best
    }

}


/// Pure geometry helpers for cue-stick / ball clearance (render layer only).
///
/// Coordinate contract (SceneKit world):
/// - Horizontal plane = X–Z, Y up; units metres.
/// - Cue pivot = strike point (cue-ball centre ± spin offset); local +z = back = −aim (flat).
/// - Tip at local z = `tipOffset + pullBack`; shaft extends +z by `shaftLength`.
/// - Elevation pivots about the strike point: euler (−elevation, yaw, 0).
private enum FrozenCueClearanceWave16 {

    static let tipRadius: Float = CuePhysics.tipContactRadius
    static let buttRadius: Float = 0.014
    static let shaftLength: Float = 1.45
    /// Tip standoff from pivot along local +z when `pullBack == 0`.
    /// Note: equals `R + 1mm` and does **not** include `tipRadius`. Rest contact therefore
    /// already violates `R + tipRadius + collisionMargin` — collision search uses a
    /// per-ball separation latch rather than widening this offset (render pivot unchanged).
    static var tipOffset: Float { AngleSceneCalculator.ballRadius + 0.001 }
    /// Conservative max backswing for occlusion span.
    /// Covers every speed's rehearsal and final backswing.
    static let maxPullBack: Float = CueStroke.maximumPullBack
    /// Visual clearance added on top of R + shaft radius (m).
    static let ballClearance: Float = 0.002
    /// Contact margin for post-contact collision probe (m).
    static let collisionMargin: Float = 0.003
    /// Sample step for collision search (≈ 1/60 s).
    static let sampleDt: TimeInterval = 1.0 / 60.0
    /// Start retracting this long before predicted contact.
    static let retractLead: TimeInterval = 0.12
    /// Retract + fade duration.
    static let retractFade: TimeInterval = 0.18
    /// Extra pull-back applied during emergency retract (along back).
    static let retractPullExtra: Float = 0.25

    // MARK: - Shaft radius (cone)

    /// Cone radius at horizontal distance `s` along back from the pivot.
    /// Linear tip→butt over the conservative occupied span
    /// `[R, R + maxPullBack + length]` so backswing tip positions stay covered.
    static func shaftRadius(atDistanceAlongBack s: Float) -> Float {
        let r = AngleSceneCalculator.ballRadius
        let s0 = r
        let s1 = r + maxPullBack + shaftLength
        let u = max(0, min(1, (s - s0) / max(1e-6, s1 - s0)))
        return tipRadius + u * (buttRadius - tipRadius)
    }

    /// Cone radius along the shaft parameter from tip (0) to butt (1).
    static func shaftRadius(alongShaftU u: Float) -> Float {
        let t = max(0, min(1, u))
        return tipRadius + t * (buttRadius - tipRadius)
    }

    // MARK: - World segment

    /// World-space tip→butt segment for the cue at a given pullBack / elevation.
    static func shaftSegment(
        strikePosition: SCNVector3,
        aimDirection: SCNVector3,
        elevation: Float,
        pullBack: Float
    ) -> (tip: SCNVector3, butt: SCNVector3) {
        let aim = normalizeFlat(aimDirection)
        let back = SCNVector3(-aim.x, 0, -aim.z)
        let yaw = atan2f(back.x, back.z)
        let tipZ = tipOffset + pullBack
        let buttZ = tipZ + shaftLength
        return (
            worldPoint(localZ: tipZ, yaw: yaw, elevation: elevation, pivot: strikePosition),
            worldPoint(localZ: buttZ, yaw: yaw, elevation: elevation, pivot: strikePosition)
        )
    }

    /// Pull-back after contact: follow-through curve then hold at `endPull`.
    static func pullBackAfterContact(tau: TimeInterval, endPull: Float, velocity: Float? = nil) -> Float {
        if tau <= CueStroke.followThroughDuration {
            return CueStroke.followThrough(at: tau, endPull: endPull, velocity: velocity)
        }
        return endPull
    }

    // MARK: - Collision search

    /// First post-contact time when any **previously separated** ball re-intersects the shaft.
    ///
    /// ## Separation latch (required — not a time/speed hack)
    /// At rest contact, `tipOffset = R+0.001` is already **inside** the collision threshold
    /// `R + tipRadius + margin` (tipOffset ignores tip radius). Soft shots keep tip≈ball for
    /// several samples after contact, so a naïve `dist < thresh` fires at τ≈1/60 and would
    /// skip the entire follow-through (violates D2).
    ///
    /// Fix: per-ball latch — a ball is a collision candidate only after it has been
    /// **outside** the threshold at least once. Cue ball rides the tip then draws back →
    /// separates then re-enters → captured. Object/third balls start outside → latch armed
    /// immediately → captured on first entry. No velocity or “skip N frames” special cases.
    ///
    /// - Parameter ballsAt: **all** ball centres keyed by stable id (cue + objects + colliders).
    /// - Returns: earliest `t*` or `nil` if none within the search window.
    static func firstCollisionTime(
        strikePosition: SCNVector3,
        aimDirection: SCNVector3,
        elevation: Float,
        endPull: Float,
        holdDuration: TimeInterval,
        velocity: Float? = nil,
        ballsAt: (TimeInterval) -> [String: SCNVector3],
        sampleDt: TimeInterval = sampleDt,
        searchHorizon: TimeInterval? = nil
    ) -> TimeInterval? {
        let horizon = searchHorizon ?? (CueStroke.followThroughDuration + holdDuration)
        guard horizon > 0, sampleDt > 0 else { return nil }
        let r = AngleSceneCalculator.ballRadius
        // Integer index loop — avoid float-step while under/overflow (FL-024).
        // Skip i=0 (exact contact frame); latch handles the soft-shot tip-envelope after that.
        let steps = Int(ceil(horizon / sampleDt)) + 1
        var hasSeparated: Set<String> = []
        for i in 1...steps {
            let t = min(horizon, TimeInterval(i) * sampleDt)
            let pull = pullBackAfterContact(tau: t, endPull: endPull, velocity: velocity)
            let seg = shaftSegment(
                strikePosition: strikePosition,
                aimDirection: aimDirection,
                elevation: elevation,
                pullBack: pull
            )
            for (id, center) in ballsAt(t) {
                if intersectsBall(center: center, tip: seg.tip, butt: seg.butt, ballRadius: r) {
                    if hasSeparated.contains(id) {
                        return t
                    }
                    // Still inside the contact envelope since strike — not a re-entry.
                } else {
                    hasSeparated.insert(id)
                }
            }
        }
        return nil
    }

    /// Distance from ball centre to tapered shaft; threshold = R + shaftR(u) + margin.
    static func clearanceDistance(
        center: SCNVector3,
        tip: SCNVector3,
        butt: SCNVector3
    ) -> (distance: Float, threshold: Float) {
        let (closest, u) = closestPointOnSegment(point: center, a: tip, b: butt)
        let dx = center.x - closest.x
        let dy = center.y - closest.y
        let dz = center.z - closest.z
        let dist = sqrtf(dx * dx + dy * dy + dz * dz)
        let shaftR = shaftRadius(alongShaftU: u)
        let r = AngleSceneCalculator.ballRadius
        return (dist, r + shaftR + collisionMargin)
    }

    /// True when sphere of radius `ballRadius` intersects the tapered shaft segment.
    static func intersectsBall(
        center: SCNVector3,
        tip: SCNVector3,
        butt: SCNVector3,
        ballRadius: Float,
        margin: Float = collisionMargin
    ) -> Bool {
        let (dist, _) = clearanceDistance(center: center, tip: tip, butt: butt)
        // Recompute threshold with the provided ballRadius (normally == AngleSceneCalculator.ballRadius).
        let (_, u) = closestPointOnSegment(point: center, a: tip, b: butt)
        let shaftR = shaftRadius(alongShaftU: u)
        return dist < ballRadius + shaftR + margin
    }

    // MARK: - Forward gap (follow-through clamp)

    /// Continuous forward travel until a finite cue section first touches an
    /// inflated obstacle sphere. Input is the rendering pivot, not a ball centre.
    static func forwardSurfaceGap(
        cueBallPosition: SCNVector3,
        aimDirection: SCNVector3,
        obstacleCenters: [SCNVector3],
        elevation: Float = 0,
        tipInset: Float = 0,
        profile: [CueSection] = CueSection.fallback
    ) -> Float {
        guard !obstacleCenters.isEmpty else { return .greatestFiniteMagnitude }
        let aim = normalizeFlat(aimDirection)
        let back = SCNVector3(-aim.x*cosf(elevation),sinf(elevation),-aim.z*cosf(elevation))
        let offset = tipOffset-max(0,min(tipInset,tipOffset-0.0005))
        let tip = SCNVector3(cueBallPosition.x+back.x*offset,
            cueBallPosition.y+back.y*offset,cueBallPosition.z+back.z*offset)
        // A sphere outside every section's inflated radius cannot reach the cue axis.
        // Square each original radius expression first; negative/NaN radii retain
        // the original per-section strict comparison semantics.
        var maximumRadiusSquared = -Float.infinity
        for section in profile {
            let radius = AngleSceneCalculator.ballRadius+section.radius+ballClearance
            let squared = radius*radius
            if maximumRadiusSquared < squared { maximumRadiusSquared = squared }
        }
        var best = Float.greatestFiniteMagnitude
        for ball in obstacleCenters {
            let d=SCNVector3(ball.x-tip.x,ball.y-tip.y,ball.z-tip.z)
            let along=d.x*back.x+d.y*back.y+d.z*back.z
            let radialSquared=max(0,d.x*d.x+d.y*d.y+d.z*d.z-along*along)
            guard radialSquared < maximumRadiusSquared else { continue }
            for section in profile {
                let radius=AngleSceneCalculator.ballRadius+section.radius+ballClearance
                guard radialSquared < radius*radius else { continue }
                let reach=sqrtf(radius*radius-radialSquared)
                // Sphere inflated by this section's radius intersects the axis
                // on [along-reach, along+reach]. The section translates toward
                // decreasing axial coordinates during follow-through.
                if along-reach > section.end { continue } // behind the finite section; moving away
                best=min(best,max(0,section.start-(along+reach)))
            }
        }
        // Leave 10 micrometres inside the safe side so Float reconstruction in
        // the pose solver cannot classify an exact tangent as penetration.
        return best == .greatestFiniteMagnitude ? best : max(0,best-0.00001)
    }

    // MARK: - Math helpers

    static func normalizeFlat(_ v: SCNVector3) -> SCNVector3 {
        let len = sqrtf(v.x * v.x + v.z * v.z)
        guard len > 1e-6 else { return SCNVector3(1, 0, 0) }
        return SCNVector3(v.x / len, 0, v.z / len)
    }

    /// SceneKit `eulerAngles = (−elevation, yaw, 0)` applied to local `(0,0,localZ)`.
    /// Composition matches SceneKit: roll(z)=0, then yaw(y), then pitch(x)=−elev
    /// (docs: components applied in reverse order of the vector). Cross-checked against
    /// `SCNNode.convertPosition` in `CueClearanceTests.test_shaftSegment_matchesSceneKitNode`.
    static func worldPoint(
        localZ: Float, yaw: Float, elevation: Float, pivot: SCNVector3
    ) -> SCNVector3 {
        let ce = cosf(elevation), se = sinf(elevation)
        let cy = cosf(yaw), sy = sinf(yaw)
        // pitch −elev about X: (0,0,z) → (0, z·sin e, z·cos e); then yaw about Y.
        let y = localZ * se
        let zFlat = localZ * ce
        return SCNVector3(
            pivot.x + zFlat * sy,
            pivot.y + y,
            pivot.z + zFlat * cy
        )
    }

    /// Closest point on segment a→b; returns (point, u∈[0,1] from a to b).
    static func closestPointOnSegment(
        point: SCNVector3, a: SCNVector3, b: SCNVector3
    ) -> (SCNVector3, Float) {
        let abx = b.x - a.x, aby = b.y - a.y, abz = b.z - a.z
        let abLenSq = abx * abx + aby * aby + abz * abz
        guard abLenSq > 1e-12 else { return (a, 0) }
        let apx = point.x - a.x, apy = point.y - a.y, apz = point.z - a.z
        let u = max(0, min(1, (apx * abx + apy * aby + apz * abz) / abLenSq))
        return (SCNVector3(a.x + abx * u, a.y + aby * u, a.z + abz * u), u)
    }
}

private enum FrozenCueStrokeWave16 {
    static var followThroughPull: Float { -3 * AngleSceneCalculator.ballRadius }
    static func clampedFollowThroughPull(
        cueBallPosition: SCNVector3,
        aimDirection: SCNVector3,
        obstacleCenters: [SCNVector3],
        elevation: Float = 0,
        tipInset: Float = 0,
        surfaceY: Float = BTTablePhysics.surfaceY,
        profile: [CueSection] = CueSection.fallback
    ) -> Float {
        let gap = FrozenCueClearanceWave16.forwardSurfaceGap(
            cueBallPosition: cueBallPosition,
            aimDirection: aimDirection,
            obstacleCenters: obstacleCenters, elevation: elevation, tipInset: tipInset, profile: profile
        )
        let ballLimit = gap == .greatestFiniteMagnitude ? followThroughPull : -min(-followThroughPull, gap)
        guard elevation > 1e-5 else { return ballLimit }
        // At positive elevation the tip is the lowest part of the cue. Stop its
        // finite cross-section above the cloth instead of following through it.
        let tipBottomRadius = FrozenCueClearanceWave16.tipRadius + 0.001
        let clothLimit = (surfaceY + tipBottomRadius + FrozenCueClearanceWave16.ballClearance - cueBallPosition.y)
            / sinf(elevation) - FrozenCueClearanceWave16.tipOffset + tipInset
        return min(0, max(ballLimit, clothLimit))
    }

}
