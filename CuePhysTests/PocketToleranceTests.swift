import XCTest
import SceneKit
@testable import CuePhys

@MainActor
final class PocketToleranceTests: XCTestCase {
    private func window(_ x: Float, _ z: Float, _ pocket: Int, table: Bool = false) throws -> PocketToleranceGeometry.Window {
        guard case .window(let w) = PocketToleranceGeometry.evaluate(x: x, z: z, pocket: pocket, useTable: table) else {
            throw NSError(domain: "Expected positive window", code: 1)
        }
        return w
    }
    func testSixPocketsHaveTangentOuterEdgesAndMatchingFullAngle() throws {
        let r = Double(AngleSceneCalculator.ballRadius)
        for pocket in 0..<6 {
            let w = try window(0, 0, pocket)
            XCTAssertEqual(w.edges.count, 2)
            XCTAssertEqual(w.standardEdges.count, 2)
            XCTAssertEqual(w.center.startX, 0, accuracy: 0.000001)
            XCTAssertEqual(w.center.startZ, 0, accuracy: 0.000001)
            var directions: [(Double, Double)] = []
            for e in w.edges {
                let x = Double(e.startX), z = Double(e.startZ)
                let dx = Double(e.endX - e.startX), dz = Double(e.endZ - e.startZ)
                let length = hypot(dx, dz)
                XCTAssertEqual(hypot(x, z), r, accuracy: 0.000001)
                XCTAssertEqual((x * dx + z * dz) / length, 0, accuracy: 0.000001)
                directions.append((dx / length, dz / length))
            }
            let a = directions[0], b = directions[1]
            let angle = abs(atan2(a.0*b.1-a.1*b.0, a.0*b.0+a.1*b.1)) * 180 / .pi
            XCTAssertEqual(angle, w.degrees, accuracy: 0.00002)

            let centerDX = Double(w.center.endX - w.center.startX)
            let centerDZ = Double(w.center.endZ - w.center.startZ)
            let centerLength = hypot(centerDX, centerDZ)
            let pocketPosition = AngleSceneCalculator.pocketPositions(surfaceY: 0)[pocket]
            let expectedCenterAngle = atan2(Double(pocketPosition.z), Double(pocketPosition.x))
            XCTAssertEqual(atan2(centerDZ, centerDX), expectedCenterAngle, accuracy: 0.000002)
            for edge in w.standardEdges {
                let dx = Double(edge.endX - edge.startX), dz = Double(edge.endZ - edge.startZ)
                XCTAssertEqual((dx * centerDZ - dz * centerDX) / centerLength, 0, accuracy: 0.000002)
                XCTAssertEqual(hypot(Double(edge.startX), Double(edge.startZ)), r, accuracy: 0.000001)
            }
        }
    }

    func testNearRailSmallWindowStillProvidesCenterAndReferencePipe() throws {
        let railZ = AngleSceneCalculator.innerWidth / 2 - AngleSceneCalculator.ballRadius - 0.002
        var witness: PocketToleranceGeometry.Window?
        for pocket in 0..<4 {
            for x in stride(from: Float(-1.0), through: Float(1.0), by: Float(0.2)) {
                for z in [railZ, -railZ] {
                    if case .window(let candidate) = PocketToleranceGeometry.evaluate(x: x, z: z,
                        pocket: pocket, useTable: false), candidate.degrees < 2 {
                        witness = candidate
                        break
                    }
                }
                if witness != nil { break }
            }
            if witness != nil { break }
        }
        let w = try XCTUnwrap(witness, "Expected a positive small-angle window next to a cushion")
        XCTAssertEqual(w.edges.count, 2)
        XCTAssertEqual(w.standardEdges.count, 2)
        XCTAssertGreaterThan(w.degrees, 0)
        XCTAssertGreaterThan(hypot(Double(w.center.endX - w.center.startX),
                                   Double(w.center.endZ - w.center.startZ)), 0)
    }
    func testNearerMiddlePocketWidensWindowAndMirrorMatches() throws {
        let far = try window(0, 0.3, 4), near = try window(0, -0.3, 4)
        XCTAssertGreaterThan(near.degrees, far.degrees)
        XCTAssertEqual(near.degrees, try window(0, 0.3, 5).degrees, accuracy: 0.0001)
    }
    func testTableAndExactAgreeOnInteriorSamples() throws {
        for (x,z) in [(Float(0.1),Float(0.2)),(-0.3,-0.2),(0.5,0.1)] {
            for p in 0..<6 {
                XCTAssertEqual(try window(x,z,p,table:true).degrees, try window(x,z,p).degrees, accuracy: 0.001)
            }
        }
    }
    func testInvalidInputAndTinyPositiveFormatting() {
        for (x,z,p) in [(Float.nan,Float(0),0),(3,0,0),(0,0,6)] {
            guard case .unavailable = PocketToleranceGeometry.evaluate(x:x,z:z,pocket:p) else { return XCTFail("Invalid input accepted") }
        }
        XCTAssertEqual(PocketToleranceGeometry.displayDegrees(0.003202), "0.003°")
        XCTAssertEqual(PocketToleranceGeometry.displayDegrees(0.0001), "<0.001°")
    }
    func testSelectionRemembersEachPocketAndOtherBallsDoNotChangeAngle() async throws {
        let vm = PocketToleranceViewModel(); vm.setupScene()
        defer { vm.suspendTeachingActivity() }
        XCTAssertTrue(vm.scene.cueBallNode?.isHidden == true)
        vm.selectPocket(at: 4)
        try await settled(vm)
        let original = vm.angleText
        vm.placeFromPalette("_1")
        XCTAssertEqual(vm.selectedTargetKey, "_1"); XCTAssertEqual(vm.selectedPocketIndex, -1)
        vm.selectPocket(at: 2)
        vm.selectTarget(key: "_3")
        XCTAssertEqual(vm.selectedPocketIndex, 4)
        try await settled(vm)
        XCTAssertEqual(vm.angleText, original); XCTAssertEqual(vm.centerLineCount, 1)
        XCTAssertEqual(vm.boundaryCount, 2); XCTAssertEqual(vm.standardPipeCount, 2)
        vm.selectTarget(key: "_1"); XCTAssertEqual(vm.selectedPocketIndex, 2)
        vm.removeFromTable("_1")
        XCTAssertEqual(vm.selectedTargetKey, "_3"); XCTAssertEqual(vm.selectedPocketIndex, 4)
        vm.removeFromTable("_3")
        XCTAssertNil(vm.selectedTargetKey); XCTAssertEqual(vm.boundaryCount, 0)
        XCTAssertEqual(vm.centerLineCount, 0); XCTAssertEqual(vm.standardPipeCount, 0)
        XCTAssertEqual(vm.angleText, "—")
    }
    func testDragKeepsPocketAndSuspensionRejectsPendingResult() async throws {
        let vm = PocketToleranceViewModel(); vm.setupScene()
        vm.selectPocket(at: 4)
        let target = try XCTUnwrap(vm.targetNode)
        vm.dragBegan(node:target)
        vm.dragMoved(node:target,worldPosition:SCNVector3(0.2,0,-0.2))
        vm.dragEnded(node:target)
        XCTAssertEqual(vm.selectedPocketIndex,4)
        vm.selectPocket(at:5); vm.selectPocket(at:4)
        try await settled(vm)
        XCTAssertEqual(vm.angleText, PocketToleranceGeometry.displayDegrees(try window(target.position.x,target.position.z,4,table:true).degrees))
        vm.selectPocket(at:5);vm.suspendTeachingActivity()
        try await Task.sleep(nanoseconds:100_000_000)
        XCTAssertEqual(vm.boundaryCount,0); XCTAssertEqual(vm.centerLineCount,0)
        vm.resumeTeachingActivity();try await settled(vm)
        XCTAssertEqual(vm.boundaryCount,2); XCTAssertEqual(vm.centerLineCount,1)
        XCTAssertEqual(vm.standardPipeCount,2)
        vm.suspendTeachingActivity()
    }
    func testKnownCornerCoverageGapDoesNotBecomePositiveWindow() {
        guard case .noStraightWindow = PocketToleranceGeometry.evaluate(x: -1.2274777889, z: -0.4381169081, pocket: 0) else {
            return XCTFail("The existing C model gap must remain explicit")
        }
    }

    func testNearRailReferencePipeRemainsAvailableForVisualisation() throws {
        for (x, z) in [(-0.35 as Float, 0.58 as Float), (-0.35, 0.56)] {
            let aim = AngleSceneCalculator.effectivePocketAimPoint(
                targetBall: .init(x, 0, z), pocketIndex: 2, surfaceY: 0)
            switch PocketToleranceGeometry.evaluate(x: x, z: z, pocket: 2, useTable: false) {
            case .window:
                XCTFail("The directed samples should exercise the unavailable/no-window path")
            case .noStraightWindow, .unavailable:
                break
            }
            let reference = try XCTUnwrap(PocketToleranceGeometry.referenceWindow(
                x: x, z: z, pocket: 2))
            XCTAssertEqual(reference.edges.count, 2)
            XCTAssertEqual(reference.standardEdges.count, 2)
            XCTAssertGreaterThan(hypot(Double(reference.center.endX - reference.center.startX),
                                       Double(reference.center.endZ - reference.center.startZ)), 0)
            XCTAssertEqual(reference.degrees, 0)
            XCTAssertEqual(reference.center.endX, aim.x, accuracy: 0.000001)
            XCTAssertEqual(reference.center.endZ, aim.z, accuracy: 0.000001)
        }
    }

    func testNearRailZeroReferenceShowsZeroWithoutStatusMessage() async throws {
        let vm = PocketToleranceViewModel()
        vm.setupScene()
        defer { vm.suspendTeachingActivity() }
        let target = try XCTUnwrap(vm.targetNode)
        target.position = .init(-0.35, vm.scene.surfaceY + AngleSceneCalculator.ballRadius, 0.58)
        vm.selectPocket(at: 2)
        try await settled(vm)
        XCTAssertEqual(vm.angleText, "0°")
        XCTAssertTrue(vm.message.isEmpty)
        XCTAssertEqual(vm.centerLineCount, 1)
        XCTAssertEqual(vm.boundaryCount, 2)
        XCTAssertEqual(vm.standardPipeCount, 2)
    }

    func testIntermediateRailClearanceKeepsMeasuredToleranceWindow() throws {
        for (x, z) in [(0.40 as Float, 0.085 as Float), (0.40, -0.28), (0.40, 0.20)] {
            let aim = AngleSceneCalculator.effectivePocketAimPoint(targetBall: .init(x, 0, z), pocketIndex: 2, surfaceY: 0)
            guard case .window(let window) = PocketToleranceGeometry.evaluate(
                x: x, z: z, pocket: 2, useTable: false) else {
                return XCTFail("Intermediate position unexpectedly fell back to zero reference: \(x), \(z)")
            }
            XCTAssertGreaterThan(window.degrees, 0)
            XCTAssertEqual(window.edges.count, 2)
            XCTAssertEqual(window.standardEdges.count, 2)
            let centerDX = window.center.endX - window.center.startX
            let centerDZ = window.center.endZ - window.center.startZ
            let aimDX = aim.x - x
            let aimDZ = aim.z - z
            XCTAssertEqual(centerDX * aimDZ - centerDZ * aimDX, 0, accuracy: 0.00001)
            for edge in window.edges + window.standardEdges {
                XCTAssertGreaterThan(hypot(edge.endX - edge.startX, edge.endZ - edge.startZ), 0)
            }
        }
    }

    func testObjectOnlyOverviewDoesNotRequireCueShot() throws {
        let vm = PocketToleranceViewModel(); vm.setupScene()
        defer { vm.suspendTeachingActivity() }
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        rig.viewportSize = CGSize(width: 800, height: 400)
        XCTAssertNil(vm.currentPlayerAim)
        XCTAssertTrue(rig.p01AnchoredTransitions)
        vm.setCameraMode(.perspective3D)
        vm.requestSurfaceOverview()
        XCTAssertTrue(rig.overviewControlSelected)
        XCTAssertTrue(vm.scene.cueBallNode?.isHidden ?? true)
    }
    func testObjectOverviewRequestedBeforeLayoutFitsAndSurvivesRoundTrip() throws {
        let vm = PocketToleranceViewModel();vm.setupScene()
        defer { vm.suspendTeachingActivity() }
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        vm.setCameraMode(.topDown2D)
        vm.setCameraMode(.perspective3D)
        vm.requestSurfaceOverview()
        let view = SCNView(frame:CGRect(x:0,y:0,width:667,height:375))
        view.scene = vm.scene;view.pointOfView = vm.scene.cameraNode
        rig.viewportSize = view.bounds.size
        for _ in 0..<600 { rig.update(deltaTime:1/60) }
        XCTAssertTrue(rig.overviewControlSelected)
        vm.setCameraMode(.topDown2D);vm.setCameraMode(.perspective3D)
        XCTAssertTrue(rig.overviewControlSelected)
        SCNTransaction.flush();view.layoutIfNeeded()
        for x in [-Float(rig.tableOuterHalfLength),Float(rig.tableOuterHalfLength)] {
            for z in [-Float(rig.tableOuterHalfWidth),Float(rig.tableOuterHalfWidth)] {
                let p = view.projectPoint(SCNVector3(x,vm.scene.surfaceY,z))
                XCTAssertGreaterThanOrEqual(p.x,0);XCTAssertLessThanOrEqual(p.x,667)
                XCTAssertGreaterThanOrEqual(p.y,0);XCTAssertLessThanOrEqual(p.y,375)
                XCTAssertGreaterThan(p.z,0);XCTAssertLessThan(p.z,1)
            }
        }
    }
    func testObjectOverviewReachesIdleAtPhoneAndPadSizes() throws {
        let sizes = [CGSize(width:667,height:375),CGSize(width:1210,height:834),CGSize(width:834,height:1210)]
        for (size,fps) in sizes.flatMap({ size in [Float(30),60,120].map { (size,$0) } }) {
            let vm = PocketToleranceViewModel();vm.setupScene()
            let rig = try XCTUnwrap(vm.scene.cameraRig)
            rig.viewportSize = size;vm.setCameraMode(.perspective3D)
            vm.requestSurfaceOverview()
            XCTAssertTrue(rig.overviewControlSelected)
            for _ in 0..<1800 { rig.update(deltaTime:1/fps) }
            let state = Mirror(reflecting:rig).children.filter { ["currentOrbit","targetOrbit","currentYaw","targetYaw","currentPivot","targetPivot"].contains($0.label ?? "") }.map { "\($0.label!):\($0.value)" }.joined(separator:"; ")
            XCTAssertFalse(rig.hasPendingDamping,"\(size): \(state)")
            vm.suspendTeachingActivity()
        }
    }
    private func settled(_ vm: PocketToleranceViewModel) async throws {
        for _ in 0..<200 {
            if vm.boundaryCount == 2 { return }
            try await Task.sleep(nanoseconds:10_000_000)
        }
        XCTFail("No latest geometry result: \(vm.message)")
    }
}

#if DEBUG
extension PocketToleranceTests {
    func testPocketMarginLanguagesKeepPrecisionAndDistinctUnavailableStates() {
        let cn = CueLanguage.simplified, tw = CueLanguage.traditional, en = CueLanguage.english
        XCTAssertEqual(cn.toleranceMessage("点击袋口选择目标"), "点击袋口选择目标")
        XCTAssertEqual(en.toleranceMessage("点击袋口选择目标"), "Tap a pocket to select it.")
        XCTAssertEqual(tw.toleranceMessage("从球库添加目标球"), "從球庫加入目標球")
        XCTAssertTrue(en.toleranceMessage("暂无直线管道；袋角附近暂无法评估").contains("pocket jaws"))
        XCTAssertEqual(en.toleranceMessage("当前球位暂无法评估"), "Can’t assess this ball position.")
        XCTAssertEqual(tw.toleranceMessage(""), "")
        XCTAssertEqual(en.toleranceMessage("unknown · 原文"), "unknown · 原文")
        XCTAssertEqual(PocketToleranceGeometry.displayDegrees(0), "—")
        XCTAssertEqual(PocketToleranceGeometry.displayDegrees(0.0008), "<0.001°")
        XCTAssertEqual(PocketToleranceGeometry.displayDegrees(0.042), "0.042°")
        XCTAssertEqual(PocketToleranceGeometry.displayDegrees(1.25), "1.25°")
        XCTAssertEqual(PocketDisplay.name(index: 0, orientation: .portrait, language: tw), "左下角袋")
        XCTAssertEqual(PocketDisplay.name(index: 0, orientation: .landscape, language: en), "top left corner pocket")
        for orientation in PocketDisplay.Orientation.allCases {
            for i in 0..<6 {
                let full = PocketDisplay.name(index: i, orientation: orientation, language: en)
                let short = en.tolerancePocket(index: i, orientation: orientation)
                XCTAssertNotNil(short)
                XCTAssertTrue(full.hasPrefix((short ?? "?").lowercased() + " "))
                XCTAssertNil(tw.tolerancePocket(index: i, orientation: orientation))
            }
        }
        XCTAssertNil(en.tolerancePocket(index: -1, orientation: .landscape))
        XCTAssertEqual(PocketDisplay.name(index: -1, orientation: .landscape, language: en), "—")
    }
}
#endif
