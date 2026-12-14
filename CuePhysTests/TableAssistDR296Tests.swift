import XCTest
import SceneKit
@testable import CuePhys

/// DR-296 (2026-09-14): 3D assist visuals + 2D zoom/pan + 2D/3D orientation parity.
/// Coordinate contract: SceneKit world, X = long axis (+X = head/break-line end), Z = short axis,
/// Y up, metres. Rotated 2D: screen-up = +X, screen-right = +Z. Landscape 2D: screen-right = +X,
/// screen-down = +Z.
@MainActor
final class TableAssistDR296Tests: XCTestCase {

    private func makeRig() -> CameraRig {
        let cam = SCNNode(); cam.camera = SCNCamera()
        return CameraRig(cameraNode: cam, tableSurfaceY: 0)
    }

    // MARK: 2D zoom / pan

    func testFitIsMinimumAndZoomIsClampedToRange() {
        let rig = makeRig()
        let view = CGSize(width: 402, height: 700)
        rig.fitRotatedTable(viewSize: view)
        let fit = rig.topDownOrthographicScale
        rig.applyTopDownZoom(factor: 0.5, focalOffset: .zero, viewSize: view, rotated: true)
        XCTAssertEqual(rig.topDownOrthographicScale, fit, accuracy: 1e-9, "cannot shrink below the fit")
        XCTAssertEqual(rig.topDownPanOffset, .zero)
        rig.applyTopDownZoom(factor: 100, focalOffset: .zero, viewSize: view, rotated: true)
        XCTAssertEqual(rig.topDownOrthographicScale, fit / CameraRig.topDownMaxZoom, accuracy: 1e-9)
        // A per-frame re-fit (auto-fit pages) must keep the user's zoom.
        rig.fitRotatedTable(viewSize: view)
        XCTAssertEqual(rig.topDownOrthographicScale, fit / CameraRig.topDownMaxZoom, accuracy: 1e-9)
        rig.resetTopDownZoom()
        XCTAssertEqual(rig.topDownOrthographicScale, fit, accuracy: 1e-9)
        XCTAssertEqual(rig.topDownPanOffset, .zero)
    }

    func testManualScalePageTreatsCurrentScaleAsMinimum() {
        let rig = makeRig()
        rig.topDownOrthographicScale = 1.5
        let view = CGSize(width: 402, height: 700)
        rig.applyTopDownZoom(factor: 0.3, focalOffset: .zero, viewSize: view, rotated: true)
        XCTAssertEqual(rig.topDownOrthographicScale, 1.5, accuracy: 1e-9)
        rig.applyTopDownZoom(factor: 2, focalOffset: .zero, viewSize: view, rotated: true)
        XCTAssertEqual(rig.topDownOrthographicScale, 0.75, accuracy: 1e-9)
    }

    /// The world point under the pinch centre must not move.
    func testAnchoredZoomKeepsFocalWorldPointFixed() {
        for rotated in [true, false] {
            let rig = makeRig()
            let view = rotated ? CGSize(width: 402, height: 700) : CGSize(width: 700, height: 402)
            if rotated { rig.fitRotatedTable(viewSize: view) } else { rig.fitLandscapeTable(viewSize: view) }
            func world(_ focal: CGPoint) -> (x: Double, z: Double) {
                let k = 2 * rig.topDownOrthographicScale / Double(view.height)
                let pan = rig.topDownPanOffset
                return rotated
                    ? (Double(pan.x) - Double(focal.y) * k, Double(pan.y) + Double(focal.x) * k)
                    : (Double(pan.x) + Double(focal.x) * k, Double(pan.y) + Double(focal.y) * k)
            }
            let focal = CGPoint(x: 60, y: -120)
            let before = world(focal)
            rig.applyTopDownZoom(factor: 1.6, focalOffset: focal, viewSize: view, rotated: rotated)
            let after = world(focal)
            // Only exact when the clamp does not bite (60/120 pt at 1.6× stays inside the table).
            XCTAssertEqual(after.x, before.x, accuracy: 1e-6, "rotated=\(rotated)")
            XCTAssertEqual(after.z, before.z, accuracy: 1e-6, "rotated=\(rotated)")
        }
    }

    /// Dragging the finger right must move the content right: rotated screen-right = +Z
    /// (camera moves −Z), landscape screen-right = +X (camera moves −X).
    func testScreenPanFollowsFingerPerMode() {
        let view = CGSize(width: 402, height: 700)
        let rotated = makeRig()
        rotated.fitRotatedTable(viewSize: view)
        rotated.applyTopDownZoom(factor: 3, focalOffset: .zero, viewSize: view, rotated: true)
        rotated.applyTopDownScreenPan(dx: 50, dy: 0, viewSize: view, rotated: true)
        XCTAssertLessThan(rotated.topDownPanOffset.y, 0)
        XCTAssertEqual(rotated.topDownPanOffset.x, 0, accuracy: 1e-9)
        rotated.applyTopDownScreenPan(dx: 0, dy: 50, viewSize: view, rotated: true)
        XCTAssertGreaterThan(rotated.topDownPanOffset.x, 0, "finger down ⇒ camera toward screen-up = +X")

        let landscape = makeRig()
        landscape.fitLandscapeTable(viewSize: CGSize(width: 700, height: 402))
        landscape.applyTopDownZoom(factor: 3, focalOffset: .zero, viewSize: CGSize(width: 700, height: 402), rotated: false)
        landscape.applyTopDownScreenPan(dx: 50, dy: 0, viewSize: CGSize(width: 700, height: 402), rotated: false)
        XCTAssertLessThan(landscape.topDownPanOffset.x, 0)
        XCTAssertEqual(landscape.topDownPanOffset.y, 0, accuracy: 1e-9)
    }

    func testPanIsClampedToTableEdgeAndZeroAtFit() {
        let rig = makeRig()
        let view = CGSize(width: 402, height: 700)
        rig.fitRotatedTable(viewSize: view)
        rig.applyTopDownScreenPan(dx: 500, dy: 500, viewSize: view, rotated: true)
        XCTAssertEqual(rig.topDownPanOffset, .zero, "whole table visible ⇒ nothing to pan to")
        rig.applyTopDownZoom(factor: 2, focalOffset: .zero, viewSize: view, rotated: true)
        rig.applyTopDownScreenPan(dx: 0, dy: 100_000, viewSize: view, rotated: true)
        let maxX = rig.tableOuterHalfLength - rig.topDownOrthographicScale
        XCTAssertEqual(Double(rig.topDownPanOffset.x), maxX, accuracy: 1e-9)
        rig.applyTopDownScreenPan(dx: -100_000, dy: 0, viewSize: view, rotated: true)
        let maxZ = max(0, rig.tableOuterHalfWidth - rig.topDownOrthographicScale * Double(view.width / view.height))
        XCTAssertEqual(Double(rig.topDownPanOffset.y), maxZ, accuracy: 1e-9)
    }

    // MARK: 2D / 3D orientation

    /// 3D overview looks from the −X (foot) end so +X (head string) is far/up like rotated 2D.
    func testOverviewCameraSitsOnFootSideLookingTowardHead() {
        let cam = SCNNode(); cam.camera = SCNCamera()
        let rig = CameraRig(cameraNode: cam, tableSurfaceY: 0)
        rig.viewportSize = CGSize(width: 402, height: 700)
        XCTAssertTrue(rig.observeWholeTable())
        rig.snapToTarget()
        XCTAssertLessThan(cam.position.x, -0.5, "camera on −X side")
        let forward = cam.simdWorldFront
        XCTAssertGreaterThan(forward.x, 0.5, "looking toward +X")
        // Default heading at init is the same.
        XCTAssertEqual(CameraRig.overviewYaw, .pi)
    }

    // MARK: Cue strike point

    func testStrikePositionAppliesVerticalSpin() {
        let cue = SCNVector3(0, 1, 0), aim = SCNVector3(1, 0, 0)
        let r = AngleSceneCalculator.ballRadius
        let high = CueStroke.strikePosition(cue: cue, aim: aim, spinX: 0, spinY: 0.5)
        XCTAssertEqual(high.y, 1 + 0.5 * r, accuracy: 1e-6)
        XCTAssertEqual(high.x, 0, accuracy: 1e-6); XCTAssertEqual(high.z, 0, accuracy: 1e-6)
        let low = CueStroke.strikePosition(cue: cue, aim: aim, spinX: 0, spinY: -0.5)
        XCTAssertEqual(low.y, 1 - 0.5 * r, accuracy: 1e-6)
        // Default keeps the legacy centre-height contract.
        XCTAssertEqual(CueStroke.strikePosition(cue: cue, aim: aim, spinX: 0.4).y, 1, accuracy: 1e-6)
    }

    func testTipInsetFollowsSphereSurface() throws {
        let r = AngleSceneCalculator.ballRadius
        XCTAssertEqual(CueStroke.tipInset(spinX: 0, spinY: 0), 0, accuracy: 1e-7)
        XCTAssertEqual(CueStroke.tipInset(spinX: 0.6, spinY: 0), r * (1 - 0.8), accuracy: 1e-6)
        XCTAssertEqual(CueStroke.tipInset(spinX: 1, spinY: 1), r, accuracy: 1e-6, "clamped at the equator")
        let scene = AngleTrainingScene(); scene.setupScene()
        let y = scene.surfaceY + AngleSceneCalculator.ballRadius
        scene.applyBallLayout(cueBallPosition: SCNVector3(-0.5, y, 0), targetBallNumber: 1, targetPosition: SCNVector3(0.3, y, 0))
        let cue = try XCTUnwrap(scene.cueBallNode)
        XCTAssertFalse(cue.isHidden)
        let strike = CueStroke.strikePosition(cue: cue.position, aim: SCNVector3(1, 0, 0), spinX: 0, spinY: 0.6)
        XCTAssertEqual(try XCTUnwrap(scene.cueTipInset(forStrike: strike)), CueStroke.tipInset(spinX: 0, spinY: 0.6), accuracy: 1e-6)
        XCTAssertNil(scene.cueTipInset(forStrike: SCNVector3(cue.position.x + 1, cue.position.y, cue.position.z)))
    }

    // MARK: Ghost ring on the cloth, merged dashes

    func testGhostRingDashesLieOnClothNotAtBallCentre() throws {
        let scene = AngleTrainingScene(); scene.setupScene()
        scene.setupVisualizationNodes()
        let ghost = try XCTUnwrap(scene.ghostBallNode)
        let dashes = ghost.childNodes.filter { $0.geometry is SCNCylinder }
        XCTAssertFalse(dashes.isEmpty)
        for dash in dashes {
            // Ghost node sits at centre height; dash bottom must touch (not sink below) the cloth.
            let bottom = dash.position.y - TrajectoryStyle.lineHint
            XCTAssertEqual(bottom, -AngleSceneCalculator.ballRadius + 0.0005, accuracy: 1e-6)
        }
        // The ghost-centre red dot rests on the cloth too (same X/Z as the centre).
        let dot = try XCTUnwrap(ghost.childNode(withName: "ghostAimDot", recursively: false))
        let dotRadius = Float(try XCTUnwrap(dot.geometry as? SCNSphere).radius)
        XCTAssertEqual(dot.position.y - dotRadius, -AngleSceneCalculator.ballRadius + 0.0005, accuracy: 1e-6)
        XCTAssertEqual(dot.position.x, 0); XCTAssertEqual(dot.position.z, 0)
    }

    func testTableDashedPolylineIsOneMergedGeometry() throws {
        let scene = AngleTrainingScene(); scene.setupScene()
        let y = scene.surfaceY + AngleSceneCalculator.ballRadius
        var nodes: [SCNNode] = []
        scene.addDashedPolyline([SCNVector3(-0.8, y, 0.2), SCNVector3(0.3, y, -0.3), SCNVector3(0.9, y, 0.4)],
                                color: .white, placement: .table, into: &nodes)
        XCTAssertEqual(nodes.count, 1, "all dashes of one polyline share one node")
        let vertices = try XCTUnwrap(nodes[0].geometry?.sources(for: .vertex).first)
        let period = TrajectoryStyle.mainDash + TrajectoryStyle.mainGap
        let length = hypotf(1.1, 0.5) + hypotf(0.6, 0.7)
        // ≥ 2 triangles (6 vertices) per dash; count dashes rather than exact vertex count.
        XCTAssertGreaterThanOrEqual(vertices.vectorCount, Int(length / period) * 6)
        let single = scene.addDashedLine(from: SCNVector3(-0.5, y, 0), to: SCNVector3(0.5, y, 0), color: .white, placement: .table)
        XCTAssertEqual(single.childNodes.filter { $0.geometry != nil }.count, 1)
        // Dash rhythm: denser than the pre-DR-296 values.
        XCTAssertLessThanOrEqual(period, 0.032 + 1e-6)
        XCTAssertLessThanOrEqual(TrajectoryStyle.hintDash + TrajectoryStyle.hintGap, 0.024 + 1e-6)
    }
}

import Metal
import UIKit
import CryptoKit

/// Wave11B only. Current Wave4 leaf clipper and current scene consumers are frozen below.
/// No old W7 workspace candidate or old test is executed.
@MainActor
final class TableAssistGroupedBoundsWave11Tests: XCTestCase {
    private struct Work {
        enum Mode: String { case solid, dashed, straight }
        let key: String
        let mode: Mode
        let points: [SCNVector3]
        let color: UIColor
        let radius: Float
        let dash: Float
        let gap: Float
    }
    private struct Fixture {
        let scene: AngleTrainingScene
        let old: FrozenTableRibbonRendererWave11
        let candidate: CandidateTableRibbonRendererWave11
        let prediction: ShotPrediction
        let completed: CompletedPredictionPresentation
        let daily: [Work]
        let secondary: [Work]
        let oldInitMS: Double
        let newInitMS: Double
    }
    func testGroupedBoundsPreserveDailyGeometryBoundaryAndPixels() throws {
        try checkBoundaryCases()
        let f = try fixture(), scene = f.scene
        var options = TrajectoryRenderer.Options.positionPlay
        options.includesSeparationLine = false
        let context = TrajectoryRenderer.Context(prediction:f.prediction,targetKey:"",pocket:nil,
            surfaceY:scene.surfaceY,showGhost:false,showLines:true)
        var actual:[SCNNode]=[]
        TrajectoryRenderer.draw(completed:f.completed,options:options,context:context,scene:scene,
                                into:&actual,detailOverride:.full)
        let old=draw(f.daily,fixture:f,old:true), candidate=draw(f.daily,fixture:f,old:false)
        try equalNodes(actual,old); try equalNodes(candidate,old)
        XCTAssertGreaterThan(vertexCount(actual),0)
        remove(actual);remove(old);remove(candidate)
        let secondaryOld=draw(f.secondary,fixture:f,old:true), secondaryNew=draw(f.secondary,fixture:f,old:false)
        try equalNodes(secondaryNew,secondaryOld)
        remove(secondaryOld);remove(secondaryNew)

        // The retained-direction entry supplies UV; do not cover it with UV-free polylines only.
        let a=try XCTUnwrap(f.daily[0].points.first),b=try XCTUnwrap(f.daily[0].points.last)
        let direct=scene.makeTableSegment(from:a,to:b,color:.white,radius:0.0028,layer:.route)
        let directOld=f.old.makeTableSegment(from:a,to:b,color:.white,radius:0.0028,layer:.route)
        try equalNodes([direct],[directOld])
        XCTAssertNotNil(direct.geometry?.sources(for:.texcoord).first)

        let renderer=SCNRenderer(device:try XCTUnwrap(MTLCreateSystemDefaultDevice()),options:nil)
        renderer.scene=scene;renderer.autoenablesDefaultLighting=false;renderer.isPlaying=false
        let camera=SCNNode();camera.camera=SCNCamera()
        camera.camera?.usesOrthographicProjection=true;camera.camera?.orthographicScale=1.0
        camera.camera?.zNear=0.01;camera.camera?.zFar=20
        camera.position=SCNVector3(0,scene.surfaceY+5,0)
        camera.eulerAngles=SCNVector3(-Float.pi/2,0,0)
        scene.rootNode.addChildNode(camera);renderer.pointOfView=camera
        let size=CGSize(width:800,height:500)
        func capture() -> UIImage {
            SCNTransaction.flush()
            return renderer.snapshot(atTime:1,with:size,antialiasingMode:.multisampling4X)
        }
        let control=capture()
        var current:[SCNNode]=[]
        TrajectoryRenderer.draw(completed:f.completed,options:options,context:context,scene:scene,
                                into:&current,detailOverride:.full)
        let prior=draw(f.daily,fixture:f,old:true)
        try equalNodes(current,prior)
        let replacements=geometryPairs(current,prior)
        remove(prior)
        // Only surface output changes in production. Keep node order/material instances
        // fixed for the image pair; independent production nodes were checked above.
        for (node,newGeometry,oldGeometry) in replacements {
            oldGeometry.materials=newGeometry.materials
            node.geometry=oldGeometry
        }
        let oldImage=capture()
        for (node,newGeometry,_) in replacements { node.geometry=newGeometry }
        let newImage=capture()
        remove(current);camera.removeFromParentNode()
        let oldPixels=try pixels(oldImage),newPixels=try pixels(newImage),empty=try pixels(control)
        XCTAssertEqual(oldPixels.count,newPixels.count);XCTAssertEqual(oldPixels.count,800*500*4)
        let difference=zip(oldPixels,newPixels).filter { $0.0 != $0.1 }.count
        let visible=zip(oldPixels,empty).filter { $0.0 != $0.1 }.count
        for (name,image) in [("wave11b-old",oldImage),("wave11b-new",newImage),("wave11b-no-assists",control)] {
            let attachment=XCTAttachment(image:image);attachment.name=name;attachment.lifetime = .keepAlways;add(attachment)
        }
        try attach(["changedRGBABytes":difference,"assistVsControlRGBABytes":visible,
                    "vertices":vertexCount(current),"clothTriangles":try XCTUnwrap(f.old.surface).triangles.count,
                    "sourceBoundary":"real daily configuration, actual solver result and actual production draw; stable node/material image pair at time 1",
                    "oldInitializerMS":f.oldInitMS,"newInitializerMS":f.newInitMS],name:"wave11b-geometry-and-pixels")
        XCTAssertGreaterThan(visible,0)
        XCTAssertEqual(difference,0,"Exact image gate; a failure rejects this mechanism without retry")
    }

    func testGroupedBoundsThirtyPairsOnRealSurfaceAndPaths() throws {
        let f=try fixture()
        let old=try XCTUnwrap(f.old.surface),new=try XCTUnwrap(f.candidate.surface)
        typealias P=TableAssistSurface.Point
        let all=old.triangles.flatMap { $0 }
        let loX=try XCTUnwrap(all.map(\.x).min()),hiX=try XCTUnwrap(all.map(\.x).max())
        let loZ=try XCTUnwrap(all.map(\.y).min()),hiZ=try XCTUnwrap(all.map(\.y).max())
        let whole=[P(loX-1,loZ-1),P(hiX+1,loZ-1),P(hiX+1,hiZ+1),P(loX-1,hiZ+1)]
        let height=f.scene.tableRouteHeight
        let wholeExpected=old.clippedConvexPolygon(whole,at:height)
        XCTAssertEqual(bits(wholeExpected),bits(new.clippedConvexPolygon(whole,at:height)))
        func measure(_ oldFirst:Bool,_ wholeControl:Bool,_ reps:Int) -> (ms:[Double],hashes:[String]) {
            var times:[Double]=[],hashes:[String]=[]
            for _ in 0..<reps {
                autoreleasepool {
                    if wholeControl {
                        let start=CACurrentMediaTime()
                        let value=oldFirst ? old.clippedConvexPolygon(whole,at:height) : new.clippedConvexPolygon(whole,at:height)
                        times.append((CACurrentMediaTime()-start)*1000)
                        hashes.append(digest(bits(value)))
                    } else {
                        let start=CACurrentMediaTime()
                        let nodes=draw(f.daily,fixture:f,old:oldFirst)
                        times.append((CACurrentMediaTime()-start)*1000)
                        hashes.append(geometryDigest(nodes));remove(nodes)
                    }
                }
            }
            return (times,hashes)
        }
        func median(_ xs:[Double]) -> Double {
            let s=xs.sorted();return (s[(s.count-1)/2]+s[s.count/2])/2
        }
        func p95(_ xs:[Double]) -> Double { xs.sorted()[Int(ceil(Double(xs.count)*0.95))-1] }
        var workloadRows:[[String:Any]]=[]
        var primaryPassed=false,controlPassed=false
        for isControl in [false,true] {
            let reps=isControl ? 2 : 8
            let warmA=measure(true,isControl,1),warmB=measure(false,isControl,1)
            XCTAssertEqual(warmA.hashes,warmB.hashes)
            var samples:[[String:Any]]=[],oldMeans:[Double]=[],newMeans:[Double]=[],changes:[Double]=[]
            for pair in 0..<30 {
                var a:(ms:[Double],hashes:[String])=([],[]),b:(ms:[Double],hashes:[String])=([],[])
                for isOld in pair.isMultiple(of:2) ? [true,false] : [false,true] {
                    let sample=measure(isOld,isControl,reps)
                    if isOld { a=sample } else { b=sample }
                }
                XCTAssertEqual(a.hashes,b.hashes)
                XCTAssertTrue(a.hashes.allSatisfy { $0 == warmA.hashes[0] })
                let am=a.ms.reduce(0,+)/Double(reps),bm=b.ms.reduce(0,+)/Double(reps)
                let change=(bm/am-1)*100
                oldMeans.append(am);newMeans.append(bm);changes.append(change)
                samples.append(["pair":pair+1,"order":pair.isMultiple(of:2) ? "AB":"BA",
                                "oldMilliseconds":a.ms,"newMilliseconds":b.ms,
                                "oldSHA256":a.hashes,"newSHA256":b.hashes,"changePercent":change])
            }
            let pairedMedian=median(changes),p95Change=(p95(newMeans)/p95(oldMeans)-1)*100
            let pass=p95Change<=5 && (isControl || pairedMedian <= -5)
            if isControl { controlPassed=pass } else { primaryPassed=pass }
            workloadRows.append(["case":isControl ? "whole-cloth-control":"actual-daily-three-path-consumers",
                                 "pairs":30,"repetitionsPerArm":reps,"warmupOldMS":warmA.ms,"warmupNewMS":warmB.ms,
                                 "samples":samples,"pairedMedianChangePercent":pairedMedian,
                                 "oldMedianMS":median(oldMeans),"newMedianMS":median(newMeans),
                                 "oldP95MS":p95(oldMeans),"newP95MS":p95(newMeans),
                                 "p95ChangePercent":p95Change,"timingGatePassed":pass])
        }
        let paths:[[String:Any]]=f.daily.map { w in
            let c=ribbonCounts(w,surface:new)
            return ["key":w.key,"mode":w.mode.rawValue,"points":w.points.count,"pointFloatBits":bits(w.points),
                    "ribbons":c.total,"validClipCalls":c.clips,"oldTriangleBoundVisits":c.clips*old.triangles.count,
                    "candidateGroupBoundVisits":c.groups,"candidateTriangleBoundVisits":c.triangles]
        }
        #if DEBUG
        let configuration="Debug"
        #else
        let configuration="Release"
        #endif
        try attach(["workloads":workloadRows,"paths":paths,"configuration":configuration,
                    "sameModuleBoundary":"old/current-candidate exact surface and scene consumer copies both in test module; actual App output bound in first method",
                    "sourceTriangleCount":old.triangles.count,"groupCount":new.testGroupCount,
                    "groupStrideBytes":new.testGroupStride,"groupNumericPayloadBytes":new.testGroupCount*new.testGroupStride,
                    "oldInitializerMS":f.oldInitMS,"newInitializerMS":f.newInitMS,
                    "wholeControlVisits":new.testBoundVisits(whole,at:height).triangles,
                    "timingKeepGatePassed":primaryPassed && controlPassed,
                    "boundary":"not allocator/RSS, full-frame GPU, device FPS or heat evidence"],name:"wave11b-thirty-pairs")
        XCTAssertTrue(primaryPassed,"Primary paired median must improve >=5%, p95 regress <=5%; no retune/retry")
        XCTAssertTrue(controlPassed,"Whole-cloth control p95 must not regress >5%")
    }

    private func checkBoundaryCases() throws {
        typealias P=TableAssistSurface.Point
        let cell=[P(-0.5,-0.5),P(0.5,-0.5),P(-0.5,0.5)]
        var surfaces=[[[P]]]()
        for n in [0,1,31,32,33,65] {
            surfaces.append((0..<n).map { i in cell.map { $0+P(Double(i%8)*2,Double(i/8)*2) } })
        }
        let regions=[[P(-1,-1),P(1,-1),P(1,-0.2),P(-1,-0.2)],
                     [P(-1,0.2),P(1,0.2),P(1,1),P(-1,1)],
                     [P(-1,-0.2),P(-0.2,-0.2),P(-0.2,0.2),P(-1,0.2)],
                     [P(0.2,-0.2),P(1,-0.2),P(1,0.2),P(0.2,0.2)]]
        surfaces.append(try regions.flatMap { try FrozenTableAssistSurfaceWave11.triangulate($0) })
        surfaces += [[cell,[]],[cell,[P(.infinity,0),P(1,0),P(0,1)]],
                     [cell,[P(.nan,0),P(1,0),P(0,1)]],
                     [cell,[P(1,0),P(.nan,0),P(0,1)]]]
        let polygons:[[P]]=[[],[P(0,0),P(0,0),P(0,0)],
                           [P(-20,-20),P(20,-20),P(20,20),P(-20,20)],
                           [P(-0.5,-0.5),P(0.5,-0.5),P(0.5,0.5),P(-0.5,0.5)],
                           [P(Double(0.5).nextDown,-0.5),P(1,-0.5),P(1,0.5),P(Double(0.5).nextDown,0.5)],
                           [P(Double(0.5).nextUp,-0.5),P(1,-0.5),P(1,0.5),P(Double(0.5).nextUp,0.5)],
                           [P(-0.2,-0.2),P(0.2,-0.2),P(0.2,0.2),P(-0.2,0.2)],
                           [P(.nan,0),P(1,0),P(0,1)]]
        var comparisons=0
        for triangles in surfaces {
            let old=FrozenTableAssistSurfaceWave11(triangles:triangles,sourceY:0)
            let candidate=CandidateTableAssistSurfaceWave11(triangles:triangles,sourceY:0)
            let production=TableAssistSurface(triangles:triangles,sourceY:0)
            for polygon in polygons {
                for points in [polygon,Array(polygon.reversed())] {
                    for h in [Float(0.001),Float(-0.0),Float.infinity] {
                        let expected=bits(old.clippedConvexPolygon(points,at:h))
                        XCTAssertEqual(bits(candidate.clippedConvexPolygon(points,at:h)),expected)
                        XCTAssertEqual(bits(production.clippedConvexPolygon(points,at:h)),expected)
                        comparisons+=1
                    }
                }
            }
        }
        try attach(["surfaceCases":surfaces.count,"polygonCases":polygons.count,
                    "comparisons":comparisons,"candidateAndProductionCompared":true],name:"wave11b-boundary-counts")
    }

    private func geometryPairs(_ current:[SCNNode],_ old:[SCNNode]) -> [(SCNNode,SCNGeometry,SCNGeometry)] {
        var result:[(SCNNode,SCNGeometry,SCNGeometry)]=[]
        for (a,b) in zip(current,old) {
            if let ga=a.geometry,let gb=b.geometry { result.append((a,ga,gb)) }
            result += geometryPairs(a.childNodes,b.childNodes)
        }
        return result
    }
    private func digest(_ values:[UInt32]) -> String {
        var canonical=values.map(\.littleEndian)
        let data=canonical.withUnsafeMutableBytes { Data($0) }
        return SHA256.hash(data:data).map { String(format:"%02x",$0) }.joined()
    }
    private func geometryDigest(_ nodes:[SCNNode]) -> String {
        var data=Data()
        func append(_ node:SCNNode) {
            if let g=node.geometry {
                for source in g.sources { data.append(sourceBytes(source)) }
                for element in g.elements { data.append(element.data) }
            }
            node.childNodes.forEach(append)
        }
        nodes.forEach(append)
        return SHA256.hash(data:data).map { String(format:"%02x",$0) }.joined()
    }

    private func sourceBytes(_ source:SCNGeometrySource) -> Data {
        let data=source.data
        var valid=Data()
        for i in 0..<source.vectorCount {
            let start=source.dataOffset+i*source.dataStride
            valid.append(data[start..<(start+source.componentsPerVector*source.bytesPerComponent)])
        }
        return valid
    }
    private func fixture() throws -> Fixture {
        let scene = AngleTrainingScene(trajectoryWidths: .interactiveTable)
        scene.configureDailyClearanceRendering()
        scene.setupScene()
        scene.setCameraMode(.perspective3D, animated: false)
        let y = scene.surfaceY + AngleSceneCalculator.ballRadius
        let cue = SCNVector3(-0.7,y,0), target = SCNVector3(0,y,0.025)
        scene.applyBallLayout(cueBallPosition: cue, targetBallNumber: 1, targetPosition: target)
        func normalized(_ p: SCNVector3) -> CanvasPoint {
            let q = AngleSceneCalculator.sceneToNormalized(position: p)
            return CanvasPoint(x: Double(q.x), y: Double(q.y))
        }
        let before = BoardSnapshot(onTable:[PositionPlayBall.cueKey:normalized(cue),"_1":normalized(target)])
        let shot = PlannedShot(targetKey:"",pocket:"",velocity:1.6,spinX:0,spinY:0.25,freeAim:CanvasPoint(x:1,y:0))
        let prediction = try XCTUnwrap(PositionPlayShotSolver.solve(before:before,shot:shot,surfaceY:scene.surfaceY))
        XCTAssertTrue(prediction.feasible); XCTAssertTrue(prediction.hasFinalTableState)
        XCTAssertFalse(try XCTUnwrap(prediction.recorder).framesByBallName.isEmpty)
        let completed = CompletedPredictionPresentation(prediction: prediction)
        let route = completed.cueRouteSections
        XCTAssertGreaterThan(route.solid.count, 1); XCTAssertGreaterThan(route.dashed.count, 1)
        XCTAssertFalse(prediction.extraBallPaths.isEmpty)
        let surface = try TableAssistSurface.load(from: scene)
        let beginOld = CACurrentMediaTime()
        let oldSurface = FrozenTableAssistSurfaceWave11(triangles: surface.triangles, sourceY: surface.sourceY, topY: surface.topY)
        let oldInitMS = (CACurrentMediaTime() - beginOld) * 1000
        let beginNew = CACurrentMediaTime()
        let newSurface = CandidateTableAssistSurfaceWave11(triangles: surface.triangles, sourceY: surface.sourceY, topY: surface.topY)
        let newInitMS = (CACurrentMediaTime() - beginNew) * 1000
        let old = FrozenTableRibbonRendererWave11(scene: scene, surface: oldSurface)
        let candidate = CandidateTableRibbonRendererWave11(scene: scene, surface: newSurface)
        var warm: [SCNNode] = []
        scene.addTablePolyline([],color:.white,radius:scene.trajectoryWidths.mainRadius,into:&warm)
        XCTAssertTrue(warm.isEmpty) // Prime only the lazy cloth surface, without geometry.
        let radius = scene.trajectoryWidths.mainRadius
        func item(_ key:String,_ points:[SCNVector3],_ mode:Work.Mode,_ color:UIColor) -> Work {
            Work(key:key,mode:mode,points:points,color:color,radius:radius,dash:TrajectoryStyle.mainDash,gap:TrajectoryStyle.mainGap)
        }
        var daily = [item("cue-solid",route.solid,.solid,TrajectoryStyle.aimColor),
                     item("cue-dashed",route.dashed,.dashed,TrajectoryStyle.aimColor)]
        // Exact full-mode draw order; free aim keeps objectPath empty and extraBallPaths board keys.
        daily.append(item("object",prediction.objectPath,.dashed,TrajectoryStyle.Presentation.current.color(TrajectoryStyle.potColor(for:""))))
        for (key,path) in prediction.extraBallPaths {
            daily.append(item(key,path,.dashed,TrajectoryStyle.Presentation.current.color(TrajectoryStyle.potColor(for:key))))
        }
        let secondary = [Work(key:"straight-hint",mode:.straight,
            points:[try XCTUnwrap(route.solid.first),try XCTUnwrap(route.solid.last)],color:.cyan,
            radius:scene.trajectoryWidths.hintRadius,dash:TrajectoryStyle.hintDash,gap:TrajectoryStyle.hintGap)]
        XCTAssertEqual(daily.filter { $0.points.count >= 2 }.count, 3)
        return Fixture(scene:scene,old:old,candidate:candidate,prediction:prediction,completed:completed,
                       daily:daily,secondary:secondary,oldInitMS:oldInitMS,newInitMS:newInitMS)
    }

    private func draw(_ work:[Work],fixture:Fixture,old:Bool) -> [SCNNode] {
        var nodes: [SCNNode] = []
        for w in work {
            switch w.mode {
            case .solid:
                if old { fixture.old.addTablePolyline(w.points,color:w.color,radius:w.radius,into:&nodes) }
                else { fixture.candidate.addTablePolyline(w.points,color:w.color,radius:w.radius,into:&nodes) }
            case .dashed:
                if old { fixture.old.addDashedPolyline(w.points,color:w.color,radius:w.radius,dash:w.dash,gap:w.gap,placement:.table,into:&nodes) }
                else { fixture.candidate.addDashedPolyline(w.points,color:w.color,radius:w.radius,dash:w.dash,gap:w.gap,placement:.table,into:&nodes) }
            case .straight:
                guard let a=w.points.first, let b=w.points.last else { continue }
                if old { nodes.append(fixture.old.addDashedLine(from:a,to:b,color:w.color,radius:w.radius,dash:w.dash,gap:w.gap,placement:.table,layer:.reference)) }
                else { nodes.append(fixture.candidate.addDashedLine(from:a,to:b,color:w.color,radius:w.radius,dash:w.dash,gap:w.gap,placement:.table,layer:.reference)) }
            }
        }
        return nodes
    }
    private func bits(_ points:[SCNVector3]) -> [UInt32] { points.flatMap { [$0.x.bitPattern,$0.y.bitPattern,$0.z.bitPattern] } }
    private func remove(_ nodes:[SCNNode]) { nodes.forEach { $0.removeFromParentNode() } }
    private func vertexCount(_ nodes:[SCNNode]) -> Int {
        nodes.reduce(0) { $0 + ($1.geometry?.sources(for:.vertex).first?.vectorCount ?? 0) + vertexCount($1.childNodes) }
    }
    private func equalNodes(_ current:[SCNNode],_ old:[SCNNode],sameParent:Bool=true,file:StaticString=#filePath,line:UInt=#line) throws {
        XCTAssertEqual(current.count,old.count,file:file,line:line)
        for (a,b) in zip(current,old) {
            XCTAssertEqual(a.name,b.name,file:file,line:line)
            XCTAssertEqual(a.renderingOrder,b.renderingOrder,file:file,line:line)
            XCTAssertEqual(a.castsShadow,b.castsShadow,file:file,line:line)
            XCTAssertEqual(a.isHidden,b.isHidden,file:file,line:line)
            XCTAssertEqual(a.opacity,b.opacity,file:file,line:line)
            XCTAssertEqual(matrixBits(a.transform),matrixBits(b.transform),file:file,line:line)
            if sameParent { XCTAssertTrue(a.parent === b.parent,file:file,line:line) }
            XCTAssertEqual(a.geometry != nil,b.geometry != nil,file:file,line:line)
            if let ga=a.geometry, let gb=b.geometry {
                XCTAssertEqual(ga.sources.count,gb.sources.count,file:file,line:line)
                for (sa,sb) in zip(ga.sources,gb.sources) {
                    XCTAssertEqual(sa.semantic,sb.semantic,file:file,line:line)
                    XCTAssertEqual(sa.vectorCount,sb.vectorCount,file:file,line:line)
                    XCTAssertEqual(sa.componentsPerVector,sb.componentsPerVector,file:file,line:line)
                    XCTAssertEqual(sa.bytesPerComponent,sb.bytesPerComponent,file:file,line:line)
                    XCTAssertEqual(sa.usesFloatComponents,sb.usesFloatComponents,file:file,line:line)
                    XCTAssertEqual(sa.dataOffset,sb.dataOffset,file:file,line:line)
                    XCTAssertEqual(sa.dataStride,sb.dataStride,file:file,line:line)
                    XCTAssertEqual(sourceBytes(sa),sourceBytes(sb),file:file,line:line)
                }
                XCTAssertEqual(ga.elements.count,gb.elements.count,file:file,line:line)
                for (ea,eb) in zip(ga.elements,gb.elements) {
                    XCTAssertEqual(ea.primitiveType,eb.primitiveType,file:file,line:line)
                    XCTAssertEqual(ea.primitiveCount,eb.primitiveCount,file:file,line:line)
                    XCTAssertEqual(ea.bytesPerIndex,eb.bytesPerIndex,file:file,line:line)
                    XCTAssertEqual(ea.indicesChannelCount,eb.indicesChannelCount,file:file,line:line)
                    XCTAssertEqual(ea.data,eb.data,file:file,line:line)
                }
                XCTAssertEqual(ga.materials.count,gb.materials.count,file:file,line:line)
                for (ma,mb) in zip(ga.materials,gb.materials) {
                    XCTAssertEqual(ma.diffuse.contents as? UIColor,mb.diffuse.contents as? UIColor,file:file,line:line)
                    XCTAssertEqual(ma.lightingModel,mb.lightingModel,file:file,line:line)
                    XCTAssertEqual(ma.readsFromDepthBuffer,mb.readsFromDepthBuffer,file:file,line:line)
                    XCTAssertEqual(ma.writesToDepthBuffer,mb.writesToDepthBuffer,file:file,line:line)
                    XCTAssertEqual(ma.isDoubleSided,mb.isDoubleSided,file:file,line:line)
                    XCTAssertEqual(ma.blendMode,mb.blendMode,file:file,line:line)
                }
            }
            // Parent objects differ for straight-line children, but their relative structure must match.
            for (ca,cb) in zip(a.childNodes,b.childNodes) {
                XCTAssertTrue(ca.parent === a); XCTAssertTrue(cb.parent === b)
            }
            try equalNodes(a.childNodes,b.childNodes,sameParent:false,file:file,line:line)
        }
    }
    private func matrixBits(_ m:SCNMatrix4) -> [UInt32] {
        [m.m11,m.m12,m.m13,m.m14,m.m21,m.m22,m.m23,m.m24,m.m31,m.m32,m.m33,m.m34,m.m41,m.m42,m.m43,m.m44].map(\.bitPattern)
    }
    private func pixels(_ image:UIImage) throws -> [UInt8] {
        let cg=try XCTUnwrap(image.cgImage)
        var bytes=[UInt8](repeating:0,count:cg.width*cg.height*4)
        let space=try XCTUnwrap(CGColorSpace(name:CGColorSpace.sRGB))
        try bytes.withUnsafeMutableBytes { raw in
            let context=try XCTUnwrap(CGContext(data:raw.baseAddress,width:cg.width,height:cg.height,
                bitsPerComponent:8,bytesPerRow:cg.width*4,space:space,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(cg,in:CGRect(x:0,y:0,width:cg.width,height:cg.height))
        }
        return bytes
    }
    private func attach(_ value:[String:Any],name:String) throws {
        let data=try JSONSerialization.data(withJSONObject:value,options:[.prettyPrinted,.sortedKeys])
        let attachment=XCTAttachment(data:data,uniformTypeIdentifier:"public.json")
        attachment.name=name; attachment.lifetime = .keepAlways; add(attachment)
    }
    // Count the original consumer loops on the exact stored path, not a synthetic 1 m estimate.
    // These are source-level container lifetimes, not measured heap allocation events.
    private func ribbonCounts(_ w:Work, surface:CandidateTableAssistSurfaceWave11) -> (total:Int,clips:Int,groups:Int,triangles:Int) {
        guard w.points.count >= 2 else { return (0,0,0,0) }
        var totalCalls=0, clipCalls=0, groupVisits=0, triangleVisits=0
        func count(_ start:SCNVector3,_ end:SCNVector3) {
            totalCalls+=1
            typealias P = TableAssistSurface.Point
            let a=P(Double(start.x),Double(start.z)),b=P(Double(end.x),Double(end.z))
            let delta=b-a,length=sqrt(delta.x*delta.x+delta.y*delta.y),width=w.radius*2
            guard length.isFinite,length>1e-8,width.isFinite,width>0 else { return }
            let side=P(-delta.y,delta.x)*(Double(width)/(2*length))
            let polygon=[a-side,b-side,b+side,a+side]
            guard polygon.allSatisfy({ $0.x.isFinite && $0.y.isFinite }),
                  abs(FrozenTableAssistSurfaceWave11.signedArea(polygon))>1e-12 else { return }
            clipCalls+=1
            let visits=surface.testBoundVisits(polygon, at: 0)
            groupVisits+=visits.groups; triangleVisits+=visits.triangles
        }
        if w.mode == .solid {
            for (a,b) in zip(w.points,w.points.dropFirst()) { count(a,b) }
            return (totalCalls,clipCalls,groupVisits,triangleVisits)
        }
        if w.mode == .straight {
            let a=w.points[0],b=w.points[w.points.count-1]
            let dx=b.x-a.x,dz=b.z-a.z,total=sqrtf(dx*dx+dz*dz)
            guard total>0.001 else { return (0,0,0,0) }
            let ux=dx/total,uz=dz/total
            var t:Float=0
            while t<total {
                let segLen=min(w.dash,total-t)
                guard segLen>0.001 else { break }
                count(SCNVector3(a.x+ux*t,a.y,a.z+uz*t),SCNVector3(a.x+ux*(t+segLen),a.y,a.z+uz*(t+segLen)))
                t+=w.dash+w.gap
            }
            return (totalCalls,clipCalls,groupVisits,triangleVisits)
        }
        guard w.dash>1e-4,w.gap>1e-4 else { return (0,0,0,0) }
        let period=w.dash+w.gap
        var arc:Float=0
        func lerp(_ a:SCNVector3,_ b:SCNVector3,_ t:Float) -> SCNVector3 {
            SCNVector3(a.x+(b.x-a.x)*t,a.y+(b.y-a.y)*t,a.z+(b.z-a.z)*t)
        }
        for i in 0..<(w.points.count-1) {
            let a=w.points[i],b=w.points[i+1],len=AngleSceneCalculator.horizontalDistance(a,b)
            guard len>1e-6 else { continue }
            let firstK=Int((arc/period).rounded(.down)),lastK=Int(((arc+len)/period).rounded(.down))
            for k in firstK...lastK {
                let onStart=Float(k)*period,s=max(onStart,arc),e=min(onStart+w.dash,arc+len)
                if e-s>1e-4 { count(lerp(a,b,(s-arc)/len),lerp(a,b,(e-arc)/len)) }
            }
            arc+=len
        }
        return (totalCalls,clipCalls,groupVisits,triangleVisits)
    }
}

struct FrozenTableAssistSurfaceWave11 {
    typealias Point = SIMD2<Double>
    let triangles: [[Point]]
    let sourceY: Float
    /// Highest vertex among the accepted bed faces (== `sourceY` for a flat bed; the
    /// bundled model's tent corners raise it to the physical plane, see `bedFaceTolerance`).
    let topY: Float
    private let bounds: [(min: Point, max: Point)]

    init(triangles: [[Point]], sourceY: Float, topY: Float? = nil) {
        self.triangles = triangles
        self.sourceY = sourceY
        self.topY = max(sourceY, topY ?? sourceY)
        self.bounds = triangles.map { triangle in
            (min: Point(triangle.map(\.x).min() ?? .infinity, triangle.map(\.y).min() ?? .infinity),
             max: Point(triangle.map(\.x).max() ?? -.infinity, triangle.map(\.y).max() ?? -.infinity))
        }
    }

    enum Failure: Error { case invalidSurface(String) }

    /// Height tolerance (1 mm) around the accepted bed band `[bedY, physicalSurfaceY]`.
    ///
    /// The bundled USDZ bed is not one flat polygon: along both long rails of the **head
    /// (+X) half**, the bed quads `x ∈ [0.03, 0.635], |z| ∈ [0.512, 0.640]` have one corner
    /// lifted to the physical plane (0.80001 vs bedY 0.79474, +5.3 mm) — a modelling defect
    /// (measured 2026-09-14, `FrozenTableAssistSurfaceWave11V63Tests`). The former `|y − bedY| < 1e-5`
    /// filter rejected those tent faces, so the footprint had two 13 cm × 60 cm holes and
    /// every projected assist (aim/pot/trace lines, 90° line, rings) was clipped away there.
    /// Nearest other `TaiNi` faces are ≥ +31 mm (cushion cloth) / −55 mm (pocket ramps),
    /// so a band up to `surfaceY + 1 mm` admits only the bed and its tent corners.
    /// `MobileClothAlignment` lifts the flat bed to `surfaceY` for display, which also
    /// flattens the tent, so lines at `displayedClothY + 1 mm` sit above the whole footprint.
    static let bedFaceTolerance: Float = 0.001

    static func load(from scene: AngleTrainingScene) throws -> FrozenTableAssistSurfaceWave11 {
        guard let bedY = try MobileClothAlignment.measuredBedY(in: scene), let table = scene.tableNode else {
            throw Failure.invalidSurface("Missing horizontal cloth surface")
        }
        let minY = bedY - Self.bedFaceTolerance
        let maxY = max(bedY, scene.surfaceY) + Self.bedFaceTolerance
        var candidates: [SCNNode] = []
        table.enumerateChildNodes { node, _ in
            if node.geometry?.materials.contains(where: { $0.name == "TaiNi" }) == true { candidates.append(node) }
        }
        var triangles: [[Point]] = []
        var topY = bedY
        for node in candidates {
            guard let geometry = node.geometry,
                  let sourceIndex = geometry.sources.firstIndex(where: { $0.semantic == .vertex }) else { continue }
            let source = geometry.sources[sourceIndex]
            // Reuse one owned data snapshot: the SceneKit Objective-C bridge
            // otherwise copies this whole buffer for each vertex on physical iOS.
            let vertexData = source.data
            let channel = geometry.geometrySourceChannels?[sourceIndex].intValue ?? 0
            guard source.usesFloatComponents, source.bytesPerComponent == 4,
                  source.componentsPerVector == 3, source.dataOffset >= 0, source.dataStride >= 12 else {
                throw Failure.invalidSurface("Unsupported cloth position buffer")
            }
            for (index, element) in geometry.elements.enumerated() {
                guard geometry.materials[index % geometry.materials.count].name == "TaiNi" else { continue }
                guard channel >= 0, channel < element.indicesChannelCount else {
                    throw Failure.invalidSurface("Invalid cloth position channel")
                }
                for face in try PocketLeatherMesh.decode(element) {
                    var world: [SCNVector3] = []
                    for offset in stride(from: channel, to: face.count, by: element.indicesChannelCount) {
                        let vertex = Int(face[offset])
                        let start = source.dataOffset + vertex * source.dataStride
                        guard vertex < source.vectorCount, start + 12 <= vertexData.count else {
                            throw Failure.invalidSurface("Cloth index outside vertex buffer")
                        }
                        let local = vertexData.withUnsafeBytes { bytes in
                            SCNVector3(bytes.loadUnaligned(fromByteOffset: start, as: Float.self),
                                       bytes.loadUnaligned(fromByteOffset: start+4, as: Float.self),
                                       bytes.loadUnaligned(fromByteOffset: start+8, as: Float.self))
                        }
                        world.append(node.convertPosition(local, to: scene.rootNode))
                    }
                    guard world.allSatisfy({ $0.x.isFinite && $0.y.isFinite && $0.z.isFinite }) else {
                        throw Failure.invalidSurface("Non-finite cloth position")
                    }
                    // Bed + its lifted tent corners only; cushion cloth and pocket ramps stay out.
                    guard world.allSatisfy({ $0.y > minY && $0.y < maxY }) else { continue }
                    topY = max(topY, world.map(\.y).max() ?? bedY)
                    triangles += try triangulate(world.map { Point(Double($0.x), Double($0.z)) })
                }
            }
        }
        guard !triangles.isEmpty else { throw Failure.invalidSurface("Empty cloth footprint") }
        return FrozenTableAssistSurfaceWave11(triangles: triangles, sourceY: bedY, topY: topY)
    }

    /// Ear clipping preserves concave face boundaries; a triangle fan would fill notches.
    static func triangulate(_ input: [Point]) throws -> [[Point]] {
        var polygon: [Point] = []
        for point in input {
            guard point.x.isFinite, point.y.isFinite else { throw Failure.invalidSurface("Non-finite polygon") }
            if polygon.last != point { polygon.append(point) }
        }
        if polygon.count > 1, polygon.first == polygon.last { polygon.removeLast() }
        guard polygon.count >= 3 else { return [] }
        let area = signedArea(polygon)
        guard abs(area) > 1e-12 else { return [] }
        if area < 0 { polygon.reverse() }
        var result: [[Point]] = []
        while polygon.count > 3 {
            var removed = false
            for i in polygon.indices {
                let before = (i + polygon.count - 1) % polygon.count
                let after = (i + 1) % polygon.count
                let a = polygon[before], b = polygon[i], c = polygon[after]
                let turn = cross(b-a, c-a)
                if abs(turn) <= 1e-12 {
                    polygon.remove(at: i); removed = true; break
                }
                guard turn > 0 else { continue }
                let blocked = polygon.indices.contains { j in
                    j != before && j != i && j != after
                        && cross(b-a, polygon[j]-a) >= -1e-12
                        && cross(c-b, polygon[j]-b) >= -1e-12
                        && cross(a-c, polygon[j]-c) >= -1e-12
                }
                if !blocked {
                    result.append([a,b,c]); polygon.remove(at: i); removed = true; break
                }
            }
            guard removed else { throw Failure.invalidSurface("Non-simple cloth polygon") }
        }
        if polygon.count == 3, signedArea(polygon) > 1e-12 { result.append(polygon) }
        return result
    }

    /// Clip a finite-width ribbon to the union of cloth triangles, leaving all holes empty.
    /// The returned vertices form independent upward-facing triangles in world coordinates.
    func ribbon(from start: SCNVector3, to end: SCNVector3, width: Float, at height: Float) -> [SCNVector3] {
        let a = Point(Double(start.x), Double(start.z)), b = Point(Double(end.x), Double(end.z))
        let delta = b-a
        let length = sqrt(delta.x*delta.x + delta.y*delta.y)
        guard length.isFinite, length > 1e-8, width.isFinite, width > 0, height.isFinite else { return [] }
        let side = Point(-delta.y, delta.x) * (Double(width) / (2 * length))
        return clippedConvexPolygon([a-side, b-side, b+side, a+side], at: height)
    }

    /// Intersect a convex display polygon with the measured cloth footprint.
    /// Input winding is normalized; no source points or physical regions change.
    @inline(never)
    func clippedConvexPolygon(_ input: [Point], at height: Float) -> [SCNVector3] {
        guard input.count >= 3, height.isFinite,
              input.allSatisfy({ $0.x.isFinite && $0.y.isFinite }) else { return [] }
        let area = Self.signedArea(input)
        guard abs(area) > 1e-12 else { return [] }
        let quad = area > 0 ? input : Array(input.reversed())
        let minX = quad.map(\.x).min()!, maxX = quad.map(\.x).max()!
        let minZ = quad.map(\.y).min()!, maxZ = quad.map(\.y).max()!
        let clippingEdges = quad.indices.map { i in
            (start: quad[i], delta: quad[(i+1) % quad.count]-quad[i])
        }
        var vertices: [SCNVector3] = []
        // Two invocation-local buffers retain capacity across clip edges and
        // source triangles. Neither aliases the immutable source geometry.
        var polygon: [Point] = []
        var clipped: [Point] = []
        for index in triangles.indices {
            let bound = bounds[index]
            guard bound.max.x >= minX, bound.min.x <= maxX,
                  bound.max.y >= minZ, bound.min.y <= maxZ else { continue }
            polygon.removeAll(keepingCapacity: true)
            polygon.append(contentsOf: triangles[index])
            for clippingEdge in clippingEdges {
                let edgeA = clippingEdge.start, edge = clippingEdge.delta
                clipped.removeAll(keepingCapacity: true)
                guard var previous = polygon.last else { break }
                var previousDistance = Self.cross(edge, previous-edgeA)
                for current in polygon {
                    let distance = Self.cross(edge, current-edgeA)
                    if (distance >= 0) != (previousDistance >= 0) {
                        let t = previousDistance / (previousDistance-distance)
                        clipped.append(previous + (current-previous)*t)
                    }
                    if distance >= 0 { clipped.append(current) }
                    previous = current; previousDistance = distance
                }
                swap(&polygon, &clipped)
            }
            guard polygon.count >= 3 else { continue }
            for i in 1..<(polygon.count-1) {
                guard abs(Self.cross(polygon[i]-polygon[0], polygon[i+1]-polygon[0])) > 1e-12 else { continue }
                for point in [polygon[0], polygon[i+1], polygon[i]] {
                    vertices.append(SCNVector3(Float(point.x), height, Float(point.y)))
                }
            }
        }
        return vertices
    }

    static func signedArea(_ polygon: [Point]) -> Double {
        guard polygon.count >= 3 else { return 0 }
        return polygon.indices.reduce(0) { $0 + cross(polygon[$1], polygon[($1+1) % polygon.count]) } / 2
    }
    private static func cross(_ a: Point, _ b: Point) -> Double { a.x*b.y-a.y*b.x }
}

struct CandidateTableAssistSurfaceWave11 {
    typealias Point = SIMD2<Double>
    let triangles: [[Point]]
    let sourceY: Float
    /// Highest vertex among the accepted bed faces (== `sourceY` for a flat bed; the
    /// bundled model's tent corners raise it to the physical plane, see `bedFaceTolerance`).
    let topY: Float
    private let bounds: [(min: Point, max: Point)]
    // Immutable unions of consecutive source bounds; no triangle is reordered.
    // A non-finite original bound keeps the original complete linear scan.
    private let boundGroups: [(min: Point, max: Point)]?

    init(triangles: [[Point]], sourceY: Float, topY: Float? = nil) {
        self.triangles = triangles
        self.sourceY = sourceY
        self.topY = max(sourceY, topY ?? sourceY)
        let bounds = triangles.map { triangle in
            (min: Point(triangle.map(\.x).min() ?? .infinity, triangle.map(\.y).min() ?? .infinity),
             max: Point(triangle.map(\.x).max() ?? -.infinity, triangle.map(\.y).max() ?? -.infinity))
        }
        self.bounds = bounds
        if bounds.allSatisfy({ $0.min.x.isFinite && $0.min.y.isFinite && $0.max.x.isFinite && $0.max.y.isFinite }) {
            var groups: [(min: Point, max: Point)] = []
            groups.reserveCapacity(bounds.count / 32 + (bounds.count % 32 == 0 ? 0 : 1))
            for start in stride(from: 0, to: bounds.count, by: 32) {
                var lower = bounds[start].min, upper = bounds[start].max
                let end = start + min(32, bounds.count - start)
                for index in (start + 1)..<end {
                    let bound = bounds[index]
                    lower.x = min(lower.x, bound.min.x); lower.y = min(lower.y, bound.min.y)
                    upper.x = max(upper.x, bound.max.x); upper.y = max(upper.y, bound.max.y)
                }
                groups.append((min: lower, max: upper))
            }
            self.boundGroups = groups
        } else {
            self.boundGroups = nil
        }
    }

    enum Failure: Error { case invalidSurface(String) }

    /// Height tolerance (1 mm) around the accepted bed band `[bedY, physicalSurfaceY]`.
    ///
    /// The bundled USDZ bed is not one flat polygon: along both long rails of the **head
    /// (+X) half**, the bed quads `x ∈ [0.03, 0.635], |z| ∈ [0.512, 0.640]` have one corner
    /// lifted to the physical plane (0.80001 vs bedY 0.79474, +5.3 mm) — a modelling defect
    /// (measured 2026-09-14, `CandidateTableAssistSurfaceWave11V63Tests`). The former `|y − bedY| < 1e-5`
    /// filter rejected those tent faces, so the footprint had two 13 cm × 60 cm holes and
    /// every projected assist (aim/pot/trace lines, 90° line, rings) was clipped away there.
    /// Nearest other `TaiNi` faces are ≥ +31 mm (cushion cloth) / −55 mm (pocket ramps),
    /// so a band up to `surfaceY + 1 mm` admits only the bed and its tent corners.
    /// `MobileClothAlignment` lifts the flat bed to `surfaceY` for display, which also
    /// flattens the tent, so lines at `displayedClothY + 1 mm` sit above the whole footprint.
    static let bedFaceTolerance: Float = 0.001

    static func load(from scene: AngleTrainingScene) throws -> CandidateTableAssistSurfaceWave11 {
        guard let bedY = try MobileClothAlignment.measuredBedY(in: scene), let table = scene.tableNode else {
            throw Failure.invalidSurface("Missing horizontal cloth surface")
        }
        let minY = bedY - Self.bedFaceTolerance
        let maxY = max(bedY, scene.surfaceY) + Self.bedFaceTolerance
        var candidates: [SCNNode] = []
        table.enumerateChildNodes { node, _ in
            if node.geometry?.materials.contains(where: { $0.name == "TaiNi" }) == true { candidates.append(node) }
        }
        var triangles: [[Point]] = []
        var topY = bedY
        for node in candidates {
            guard let geometry = node.geometry,
                  let sourceIndex = geometry.sources.firstIndex(where: { $0.semantic == .vertex }) else { continue }
            let source = geometry.sources[sourceIndex]
            // Reuse one owned data snapshot: the SceneKit Objective-C bridge
            // otherwise copies this whole buffer for each vertex on physical iOS.
            let vertexData = source.data
            let channel = geometry.geometrySourceChannels?[sourceIndex].intValue ?? 0
            guard source.usesFloatComponents, source.bytesPerComponent == 4,
                  source.componentsPerVector == 3, source.dataOffset >= 0, source.dataStride >= 12 else {
                throw Failure.invalidSurface("Unsupported cloth position buffer")
            }
            for (index, element) in geometry.elements.enumerated() {
                guard geometry.materials[index % geometry.materials.count].name == "TaiNi" else { continue }
                guard channel >= 0, channel < element.indicesChannelCount else {
                    throw Failure.invalidSurface("Invalid cloth position channel")
                }
                for face in try PocketLeatherMesh.decode(element) {
                    var world: [SCNVector3] = []
                    for offset in stride(from: channel, to: face.count, by: element.indicesChannelCount) {
                        let vertex = Int(face[offset])
                        let start = source.dataOffset + vertex * source.dataStride
                        guard vertex < source.vectorCount, start + 12 <= vertexData.count else {
                            throw Failure.invalidSurface("Cloth index outside vertex buffer")
                        }
                        let local = vertexData.withUnsafeBytes { bytes in
                            SCNVector3(bytes.loadUnaligned(fromByteOffset: start, as: Float.self),
                                       bytes.loadUnaligned(fromByteOffset: start+4, as: Float.self),
                                       bytes.loadUnaligned(fromByteOffset: start+8, as: Float.self))
                        }
                        world.append(node.convertPosition(local, to: scene.rootNode))
                    }
                    guard world.allSatisfy({ $0.x.isFinite && $0.y.isFinite && $0.z.isFinite }) else {
                        throw Failure.invalidSurface("Non-finite cloth position")
                    }
                    // Bed + its lifted tent corners only; cushion cloth and pocket ramps stay out.
                    guard world.allSatisfy({ $0.y > minY && $0.y < maxY }) else { continue }
                    topY = max(topY, world.map(\.y).max() ?? bedY)
                    triangles += try triangulate(world.map { Point(Double($0.x), Double($0.z)) })
                }
            }
        }
        guard !triangles.isEmpty else { throw Failure.invalidSurface("Empty cloth footprint") }
        return CandidateTableAssistSurfaceWave11(triangles: triangles, sourceY: bedY, topY: topY)
    }

    /// Ear clipping preserves concave face boundaries; a triangle fan would fill notches.
    static func triangulate(_ input: [Point]) throws -> [[Point]] {
        var polygon: [Point] = []
        for point in input {
            guard point.x.isFinite, point.y.isFinite else { throw Failure.invalidSurface("Non-finite polygon") }
            if polygon.last != point { polygon.append(point) }
        }
        if polygon.count > 1, polygon.first == polygon.last { polygon.removeLast() }
        guard polygon.count >= 3 else { return [] }
        let area = signedArea(polygon)
        guard abs(area) > 1e-12 else { return [] }
        if area < 0 { polygon.reverse() }
        var result: [[Point]] = []
        while polygon.count > 3 {
            var removed = false
            for i in polygon.indices {
                let before = (i + polygon.count - 1) % polygon.count
                let after = (i + 1) % polygon.count
                let a = polygon[before], b = polygon[i], c = polygon[after]
                let turn = cross(b-a, c-a)
                if abs(turn) <= 1e-12 {
                    polygon.remove(at: i); removed = true; break
                }
                guard turn > 0 else { continue }
                let blocked = polygon.indices.contains { j in
                    j != before && j != i && j != after
                        && cross(b-a, polygon[j]-a) >= -1e-12
                        && cross(c-b, polygon[j]-b) >= -1e-12
                        && cross(a-c, polygon[j]-c) >= -1e-12
                }
                if !blocked {
                    result.append([a,b,c]); polygon.remove(at: i); removed = true; break
                }
            }
            guard removed else { throw Failure.invalidSurface("Non-simple cloth polygon") }
        }
        if polygon.count == 3, signedArea(polygon) > 1e-12 { result.append(polygon) }
        return result
    }

    /// Clip a finite-width ribbon to the union of cloth triangles, leaving all holes empty.
    /// The returned vertices form independent upward-facing triangles in world coordinates.
    func ribbon(from start: SCNVector3, to end: SCNVector3, width: Float, at height: Float) -> [SCNVector3] {
        let a = Point(Double(start.x), Double(start.z)), b = Point(Double(end.x), Double(end.z))
        let delta = b-a
        let length = sqrt(delta.x*delta.x + delta.y*delta.y)
        guard length.isFinite, length > 1e-8, width.isFinite, width > 0, height.isFinite else { return [] }
        let side = Point(-delta.y, delta.x) * (Double(width) / (2 * length))
        return clippedConvexPolygon([a-side, b-side, b+side, a+side], at: height)
    }

    /// Intersect a convex display polygon with the measured cloth footprint.
    /// Input winding is normalized; no source points or physical regions change.
    @inline(never)
    func clippedConvexPolygon(_ input: [Point], at height: Float) -> [SCNVector3] {
        guard input.count >= 3, height.isFinite,
              input.allSatisfy({ $0.x.isFinite && $0.y.isFinite }) else { return [] }
        let area = Self.signedArea(input)
        guard abs(area) > 1e-12 else { return [] }
        let quad = area > 0 ? input : Array(input.reversed())
        let minX = quad.map(\.x).min()!, maxX = quad.map(\.x).max()!
        let minZ = quad.map(\.y).min()!, maxZ = quad.map(\.y).max()!
        let clippingEdges = quad.indices.map { i in
            (start: quad[i], delta: quad[(i+1) % quad.count]-quad[i])
        }
        var vertices: [SCNVector3] = []
        // Two invocation-local buffers retain capacity across clip edges and
        // source triangles. Neither aliases the immutable source geometry.
        var polygon: [Point] = []
        var clipped: [Point] = []
        let groupSize = boundGroups == nil ? max(1, triangles.count) : 32
        for start in stride(from: 0, to: triangles.count, by: groupSize) {
            if let boundGroups {
                let group = boundGroups[start / 32]
                guard group.max.x >= minX, group.min.x <= maxX,
                      group.max.y >= minZ, group.min.y <= maxZ else { continue }
            }
            let end = start + min(groupSize, triangles.count - start)
            for index in start..<end {
                let bound = bounds[index]
                guard bound.max.x >= minX, bound.min.x <= maxX,
                      bound.max.y >= minZ, bound.min.y <= maxZ else { continue }
                polygon.removeAll(keepingCapacity: true)
                polygon.append(contentsOf: triangles[index])
                for clippingEdge in clippingEdges {
                    let edgeA = clippingEdge.start, edge = clippingEdge.delta
                    clipped.removeAll(keepingCapacity: true)
                    guard var previous = polygon.last else { break }
                    var previousDistance = Self.cross(edge, previous-edgeA)
                    for current in polygon {
                        let distance = Self.cross(edge, current-edgeA)
                        if (distance >= 0) != (previousDistance >= 0) {
                            let t = previousDistance / (previousDistance-distance)
                            clipped.append(previous + (current-previous)*t)
                        }
                        if distance >= 0 { clipped.append(current) }
                        previous = current; previousDistance = distance
                    }
                    swap(&polygon, &clipped)
                }
                guard polygon.count >= 3 else { continue }
                for i in 1..<(polygon.count-1) {
                    guard abs(Self.cross(polygon[i]-polygon[0], polygon[i+1]-polygon[0])) > 1e-12 else { continue }
                    for point in [polygon[0], polygon[i+1], polygon[i]] {
                        vertices.append(SCNVector3(Float(point.x), height, Float(point.y)))
                    }
                }
            }
        }
        return vertices
    }

    static func signedArea(_ polygon: [Point]) -> Double {
        guard polygon.count >= 3 else { return 0 }
        return polygon.indices.reduce(0) { $0 + cross(polygon[$1], polygon[($1+1) % polygon.count]) } / 2
    }
    private static func cross(_ a: Point, _ b: Point) -> Double { a.x*b.y-a.y*b.x }
}

// Test-only inspection; never included in the production patch or timed path.
extension CandidateTableAssistSurfaceWave11 {
    var testGroupCount:Int { boundGroups?.count ?? 0 }
    var testGroupStride:Int { MemoryLayout<(min:Point,max:Point)>.stride }
    func testBoundVisits(_ input:[Point],at height:Float) -> (groups:Int,triangles:Int) {
        guard input.count>=3,height.isFinite,input.allSatisfy({ $0.x.isFinite && $0.y.isFinite }) else { return (0,0) }
        let area=Self.signedArea(input)
        guard abs(area)>1e-12 else { return (0,0) }
        let quad=area>0 ? input:Array(input.reversed())
        let minX=quad.map(\.x).min()!,maxX=quad.map(\.x).max()!
        let minZ=quad.map(\.y).min()!,maxZ=quad.map(\.y).max()!
        var groups=0,leaves=0
        let groupSize=boundGroups == nil ? max(1,triangles.count):32
        for start in stride(from:0,to:triangles.count,by:groupSize) {
            if let boundGroups {
                groups+=1
                let group=boundGroups[start/32]
                guard group.max.x>=minX,group.min.x<=maxX,group.max.y>=minZ,group.min.y<=maxZ else { continue }
            }
            leaves+=min(groupSize,triangles.count-start)
        }
        return (groups,leaves)
    }
}

@MainActor
private final class FrozenTableRibbonRendererWave11 {
    typealias AssistLinePlacement = AngleTrainingScene.AssistLinePlacement
    typealias TableAssistLayer = AngleTrainingScene.TableAssistLayer
    let scene: AngleTrainingScene
    let surface: FrozenTableAssistSurfaceWave11?
    var rootNode: SCNNode { scene.rootNode }
    var visualizationRootNode: SCNNode { scene.visualizationRootNode }
    var surfaceY: Float { scene.surfaceY }
    var mobileRendering: Bool { scene.mobileRendering }
    var trajectoryWidths: TrajectoryStyle.Widths { scene.trajectoryWidths }
    init(scene: AngleTrainingScene, surface: FrozenTableAssistSurfaceWave11) { self.scene = scene; self.surface = surface }
    private func loadedAssistSurface() -> FrozenTableAssistSurfaceWave11? { surface }
    private func displayedClothY(_ surface: FrozenTableAssistSurfaceWave11) -> Float {
        // Mirror the existing MobileClothAlignment lift contract; no physical Y is changed.
        let lift = surfaceY - surface.sourceY
        if mobileRendering && lift > 0.0001 && lift < AngleSceneCalculator.ballRadius / 2 { return surfaceY }
        // Unlifted pipelines (thumbnails, exporter, figures) still draw the bed's tent
        // corners up to `topY`; assists must clear them or they are depth-culled there.
        return surface.topY
    }


    /// One clipped mesh for a continuous rolling curve, even with many recorded samples.
    func addTablePolyline(_ points:[SCNVector3], color:UIColor, radius:Float, into nodes:inout [SCNNode]) {
        guard let surface=loadedAssistSurface() else {
            for (a,b) in zip(points,points.dropFirst()) {
                nodes.append(addLine(from:a,to:b,color:color,radius:radius,placement:.table))
            }
            return
        }
        let vertices=zip(points,points.dropFirst()).flatMap { a,b in
            tableRibbonVertices(from:a,to:b,radius:radius,surface:surface)
        }
        guard !vertices.isEmpty else { return }
        let node=makeTableAssistNode(vertices:vertices,color:color,layer:.route)
        visualizationRootNode.addChildNode(node)
        nodes.append(node)
    }

    private func tableRibbonVertices(from start: SCNVector3, to end: SCNVector3,
                                     radius: Float, surface: FrozenTableAssistSurfaceWave11) -> [SCNVector3] {
        surface.ribbon(from: start, to: end, width: radius * 2, at: displayedClothY(surface) + 0.001)
    }

    /// One flat assist node from already-clipped triangles (constant colour, no depth write).
    private func makeTableAssistNode(vertices: [SCNVector3], uv: [CGPoint]? = nil,
                                     color: UIColor, layer: TableAssistLayer, reusing node: SCNNode? = nil) -> SCNNode {
        let node = node ?? SCNNode()
        guard !vertices.isEmpty else { node.geometry = nil; return node }
        var sources = [SCNGeometrySource(vertices: vertices)]
        if let uv { sources.append(SCNGeometrySource(textureCoordinates: uv)) }
        let geometry = SCNGeometry(sources: sources, elements: [
            SCNGeometryElement(indices: (0..<vertices.count).map(Int32.init), primitiveType: .triangles)])
        let material = node.geometry?.firstMaterial ?? SCNMaterial()
        material.diffuse.contents = color
        material.lightingModel = .constant
        material.readsFromDepthBuffer = true
        material.writesToDepthBuffer = false
        geometry.materials = [material]
        node.geometry = geometry
        node.transform = SCNMatrix4Identity
        node.renderingOrder = layer.rawValue
        node.name = "tableProjectedAssist"
        node.castsShadow = false
        return node
    }

    func makeTableSegment(from start: SCNVector3, to end: SCNVector3,
                                  color: UIColor, radius: Float, layer: TableAssistLayer = .route,
                                  reusing node: SCNNode? = nil) -> SCNNode {
        guard let surface = loadedAssistSurface() else {
            let replacement = makeSegment(from: start, to: end, color: color, radius: radius)
            guard let node else { return replacement }
            node.geometry = replacement.geometry
            node.transform = replacement.transform
            node.castsShadow = false
            return node
        }
        let vertices = tableRibbonVertices(from: start, to: end, radius: radius, surface: surface)
        let dx = end.x - start.x, dz = end.z - start.z
        let lengthSquared = dx * dx + dz * dz
        let uv = vertices.map { point in
            CGPoint(x: 0.5, y: CGFloat(((point.x - start.x) * dx + (point.z - start.z) * dz) / lengthSquared))
        }
        return makeTableAssistNode(vertices: vertices, uv: uv, color: color, layer: layer, reusing: node)
    }

    @discardableResult
    func addLine(from start: SCNVector3, to end: SCNVector3, color: UIColor, radius: Float = 0.003,
                 placement: AssistLinePlacement = .spatial, layer: TableAssistLayer = .route) -> SCNNode {
        if placement == .table {
            let node = makeTableSegment(from: start, to: end, color: color, radius: radius, layer: layer)
            visualizationRootNode.addChildNode(node)
            return node
        }
        let dx = end.x - start.x
        let dy = end.y - start.y
        let dz = end.z - start.z
        let length = sqrtf(dx * dx + dy * dy + dz * dz)
        guard length > 0.001 else { return SCNNode() }

        let cylinder = SCNCylinder(radius: CGFloat(radius), height: CGFloat(length))
        let material = SCNMaterial()
        material.diffuse.contents = color
        material.lightingModel = .constant
        cylinder.materials = [material]

        let node = SCNNode(geometry: cylinder)
        node.castsShadow = false
        node.position = SCNVector3(
            (start.x + end.x) / 2,
            (start.y + end.y) / 2,
            (start.z + end.z) / 2
        )
        node.look(at: SCNVector3(end.x, end.y, end.z),
                  up: rootNode.worldUp,
                  localFront: SCNVector3(0, 1, 0))

        visualizationRootNode.addChildNode(node)
        return node
    }

    func removeLine(_ node: SCNNode) {
        node.removeFromParentNode()
    }

    /// 画一条虚线（由等距短实线段拼成），用于真实模式下的「理想路线」对照。
    /// 返回的父节点持有所有段，便于统一清理。
    func addDashedLine(from start: SCNVector3, to end: SCNVector3, color: UIColor,
                       radius: Float = 0.003, dash: Float = TrajectoryStyle.hintDash,
                       gap: Float = TrajectoryStyle.hintGap,
                       placement: AssistLinePlacement = .spatial, layer: TableAssistLayer = .route) -> SCNNode {
        makeDashedLine(from: start, to: end, color: color, radius: radius, dash: dash,
                       gap: gap, placement: placement, layer: layer)
    }

    private func makeDashedLine(from start: SCNVector3, to end: SCNVector3, color: UIColor,
                                radius: Float, dash: Float, gap: Float,
                                placement: AssistLinePlacement, layer: TableAssistLayer,
                                reusing cached: SCNNode? = nil) -> SCNNode {
        let parent = cached ?? SCNNode()
        let reusable = parent.childNodes.first
        let dx = end.x - start.x, dy = placement == .table ? 0 : end.y - start.y, dz = end.z - start.z
        let total = sqrtf(dx * dx + dy * dy + dz * dz)
        guard total > 0.001 else {
            parent.childNodes.forEach { $0.removeFromParentNode() }
            return parent
        }
        let ux = dx / total, uy = dy / total, uz = dz / total
        let stride = dash + gap
        // Table placement merges every dash into one clipped geometry (DR-296:
        // shorter dashes ×2.4 the segment count; one node per line keeps the
        // scene graph flat). Spatial placement keeps one cylinder per dash.
        let tableSurface = placement == .table ? loadedAssistSurface() : nil
        if tableSurface == nil { parent.childNodes.forEach { $0.removeFromParentNode() } }
        var merged: [SCNVector3] = []
        var t: Float = 0
        while t < total {
            let segLen = min(dash, total - t)
            guard segLen > 0.001 else { break }
            let a = SCNVector3(start.x + ux * t, start.y + uy * t, start.z + uz * t)
            let b = SCNVector3(start.x + ux * (t + segLen),
                               start.y + uy * (t + segLen),
                               start.z + uz * (t + segLen))
            if let tableSurface {
                merged += tableRibbonVertices(from: a, to: b, radius: radius, surface: tableSurface)
            } else {
                parent.addChildNode(makeSegment(from: a, to: b, color: color, radius: radius))
            }
            t += stride
        }
        if !merged.isEmpty {
            let child = makeTableAssistNode(vertices: merged, color: color, layer: layer, reusing: reusable)
            if child.parent !== parent { parent.addChildNode(child) }
        } else if tableSurface != nil {
            reusable?.geometry = nil
        }
        if parent.parent !== visualizationRootNode { visualizationRootNode.addChildNode(parent) }
        return parent
    }

    /// 不挂载到 root 的单段圆柱，供 `addDashedLine` 组装。
    private func makeSegment(from start: SCNVector3, to end: SCNVector3,
                             color: UIColor, radius: Float) -> SCNNode {
        let dx = end.x - start.x, dy = end.y - start.y, dz = end.z - start.z
        let length = sqrtf(dx * dx + dy * dy + dz * dz)
        let cylinder = SCNCylinder(radius: CGFloat(radius), height: CGFloat(max(length, 0.0005)))
        let material = SCNMaterial()
        material.diffuse.contents = color
        material.lightingModel = .constant
        cylinder.materials = [material]
        let node = SCNNode(geometry: cylinder)
        node.castsShadow = false
        node.position = SCNVector3((start.x + end.x) / 2, (start.y + end.y) / 2, (start.z + end.z) / 2)
        node.look(at: SCNVector3(end.x, end.y, end.z), up: rootNode.worldUp,
                  localFront: SCNVector3(0, 1, 0))
        return node
    }

    // MARK: - Trajectory polylines（线语言 v2，问题集合条 12）

    /// 沿折线按**弧长**铺虚线：真实轨迹采样点很密，逐段 `addDashedLine` 会退化成实线；
    /// 这里按整数周期索引遍历 on 段再与折线段求交（FL-024 教训：浮点相位累积推进会因
    /// Float 精度下 step 下溢为 0 导致主线程死循环；整数索引循环有界，必然终止）。
    func addDashedPolyline(_ pts: [SCNVector3], color: UIColor,
                           radius: Float? = nil,
                           dash: Float = TrajectoryStyle.mainDash,
                           gap: Float = TrajectoryStyle.mainGap,
                           placement: AssistLinePlacement = .spatial,
                           into nodes: inout [SCNNode]) {
        guard pts.count >= 2, dash > 1e-4, gap > 1e-4 else { return }
        let radius = radius ?? trajectoryWidths.mainRadius
        let period = dash + gap
        var arc: Float = 0
        func lerp(_ a: SCNVector3, _ b: SCNVector3, _ t: Float) -> SCNVector3 {
            SCNVector3(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t)
        }
        // Table placement: all dashes of the polyline become one clipped geometry (DR-296).
        let tableSurface = placement == .table ? loadedAssistSurface() : nil
        var merged: [SCNVector3] = []
        for i in 0..<(pts.count - 1) {
            let a = pts[i], b = pts[i + 1]
            let horizontal = AngleSceneCalculator.horizontalDistance(a, b)
            let len = placement == .table ? horizontal : hypot(horizontal, b.y - a.y)
            guard len > 1e-6 else { continue }
            let firstK = Int((arc / period).rounded(.down))
            let lastK = Int(((arc + len) / period).rounded(.down))
            for k in firstK...lastK {
                let onStart = Float(k) * period
                let s = max(onStart, arc)
                let e = min(onStart + dash, arc + len)
                guard e - s > 1e-4 else { continue }
                let from = lerp(a, b, (s - arc) / len), to = lerp(a, b, (e - arc) / len)
                if let tableSurface {
                    merged += tableRibbonVertices(from: from, to: to, radius: radius, surface: tableSurface)
                } else {
                    nodes.append(addLine(from: from, to: to, color: color, radius: radius, placement: placement))
                }
            }
            arc += len
        }
        if !merged.isEmpty {
            let node = makeTableAssistNode(vertices: merged, color: color, layer: .route)
            rootNode.addChildNode(node)
            nodes.append(node)
        }
    }


}

@MainActor
private final class CandidateTableRibbonRendererWave11 {
    typealias AssistLinePlacement = AngleTrainingScene.AssistLinePlacement
    typealias TableAssistLayer = AngleTrainingScene.TableAssistLayer
    let scene: AngleTrainingScene
    let surface: CandidateTableAssistSurfaceWave11?
    var rootNode: SCNNode { scene.rootNode }
    var visualizationRootNode: SCNNode { scene.visualizationRootNode }
    var surfaceY: Float { scene.surfaceY }
    var mobileRendering: Bool { scene.mobileRendering }
    var trajectoryWidths: TrajectoryStyle.Widths { scene.trajectoryWidths }
    init(scene: AngleTrainingScene, surface: CandidateTableAssistSurfaceWave11) { self.scene = scene; self.surface = surface }
    private func loadedAssistSurface() -> CandidateTableAssistSurfaceWave11? { surface }
    private func displayedClothY(_ surface: CandidateTableAssistSurfaceWave11) -> Float {
        // Mirror the existing MobileClothAlignment lift contract; no physical Y is changed.
        let lift = surfaceY - surface.sourceY
        if mobileRendering && lift > 0.0001 && lift < AngleSceneCalculator.ballRadius / 2 { return surfaceY }
        // Unlifted pipelines (thumbnails, exporter, figures) still draw the bed's tent
        // corners up to `topY`; assists must clear them or they are depth-culled there.
        return surface.topY
    }


    /// One clipped mesh for a continuous rolling curve, even with many recorded samples.
    func addTablePolyline(_ points:[SCNVector3], color:UIColor, radius:Float, into nodes:inout [SCNNode]) {
        guard let surface=loadedAssistSurface() else {
            for (a,b) in zip(points,points.dropFirst()) {
                nodes.append(addLine(from:a,to:b,color:color,radius:radius,placement:.table))
            }
            return
        }
        let vertices=zip(points,points.dropFirst()).flatMap { a,b in
            tableRibbonVertices(from:a,to:b,radius:radius,surface:surface)
        }
        guard !vertices.isEmpty else { return }
        let node=makeTableAssistNode(vertices:vertices,color:color,layer:.route)
        visualizationRootNode.addChildNode(node)
        nodes.append(node)
    }

    private func tableRibbonVertices(from start: SCNVector3, to end: SCNVector3,
                                     radius: Float, surface: CandidateTableAssistSurfaceWave11) -> [SCNVector3] {
        surface.ribbon(from: start, to: end, width: radius * 2, at: displayedClothY(surface) + 0.001)
    }

    /// One flat assist node from already-clipped triangles (constant colour, no depth write).
    private func makeTableAssistNode(vertices: [SCNVector3], uv: [CGPoint]? = nil,
                                     color: UIColor, layer: TableAssistLayer, reusing node: SCNNode? = nil) -> SCNNode {
        let node = node ?? SCNNode()
        guard !vertices.isEmpty else { node.geometry = nil; return node }
        var sources = [SCNGeometrySource(vertices: vertices)]
        if let uv { sources.append(SCNGeometrySource(textureCoordinates: uv)) }
        let geometry = SCNGeometry(sources: sources, elements: [
            SCNGeometryElement(indices: (0..<vertices.count).map(Int32.init), primitiveType: .triangles)])
        let material = node.geometry?.firstMaterial ?? SCNMaterial()
        material.diffuse.contents = color
        material.lightingModel = .constant
        material.readsFromDepthBuffer = true
        material.writesToDepthBuffer = false
        geometry.materials = [material]
        node.geometry = geometry
        node.transform = SCNMatrix4Identity
        node.renderingOrder = layer.rawValue
        node.name = "tableProjectedAssist"
        node.castsShadow = false
        return node
    }

    func makeTableSegment(from start: SCNVector3, to end: SCNVector3,
                                  color: UIColor, radius: Float, layer: TableAssistLayer = .route,
                                  reusing node: SCNNode? = nil) -> SCNNode {
        guard let surface = loadedAssistSurface() else {
            let replacement = makeSegment(from: start, to: end, color: color, radius: radius)
            guard let node else { return replacement }
            node.geometry = replacement.geometry
            node.transform = replacement.transform
            node.castsShadow = false
            return node
        }
        let vertices = tableRibbonVertices(from: start, to: end, radius: radius, surface: surface)
        let dx = end.x - start.x, dz = end.z - start.z
        let lengthSquared = dx * dx + dz * dz
        let uv = vertices.map { point in
            CGPoint(x: 0.5, y: CGFloat(((point.x - start.x) * dx + (point.z - start.z) * dz) / lengthSquared))
        }
        return makeTableAssistNode(vertices: vertices, uv: uv, color: color, layer: layer, reusing: node)
    }

    @discardableResult
    func addLine(from start: SCNVector3, to end: SCNVector3, color: UIColor, radius: Float = 0.003,
                 placement: AssistLinePlacement = .spatial, layer: TableAssistLayer = .route) -> SCNNode {
        if placement == .table {
            let node = makeTableSegment(from: start, to: end, color: color, radius: radius, layer: layer)
            visualizationRootNode.addChildNode(node)
            return node
        }
        let dx = end.x - start.x
        let dy = end.y - start.y
        let dz = end.z - start.z
        let length = sqrtf(dx * dx + dy * dy + dz * dz)
        guard length > 0.001 else { return SCNNode() }

        let cylinder = SCNCylinder(radius: CGFloat(radius), height: CGFloat(length))
        let material = SCNMaterial()
        material.diffuse.contents = color
        material.lightingModel = .constant
        cylinder.materials = [material]

        let node = SCNNode(geometry: cylinder)
        node.castsShadow = false
        node.position = SCNVector3(
            (start.x + end.x) / 2,
            (start.y + end.y) / 2,
            (start.z + end.z) / 2
        )
        node.look(at: SCNVector3(end.x, end.y, end.z),
                  up: rootNode.worldUp,
                  localFront: SCNVector3(0, 1, 0))

        visualizationRootNode.addChildNode(node)
        return node
    }

    func removeLine(_ node: SCNNode) {
        node.removeFromParentNode()
    }

    /// 画一条虚线（由等距短实线段拼成），用于真实模式下的「理想路线」对照。
    /// 返回的父节点持有所有段，便于统一清理。
    func addDashedLine(from start: SCNVector3, to end: SCNVector3, color: UIColor,
                       radius: Float = 0.003, dash: Float = TrajectoryStyle.hintDash,
                       gap: Float = TrajectoryStyle.hintGap,
                       placement: AssistLinePlacement = .spatial, layer: TableAssistLayer = .route) -> SCNNode {
        makeDashedLine(from: start, to: end, color: color, radius: radius, dash: dash,
                       gap: gap, placement: placement, layer: layer)
    }

    private func makeDashedLine(from start: SCNVector3, to end: SCNVector3, color: UIColor,
                                radius: Float, dash: Float, gap: Float,
                                placement: AssistLinePlacement, layer: TableAssistLayer,
                                reusing cached: SCNNode? = nil) -> SCNNode {
        let parent = cached ?? SCNNode()
        let reusable = parent.childNodes.first
        let dx = end.x - start.x, dy = placement == .table ? 0 : end.y - start.y, dz = end.z - start.z
        let total = sqrtf(dx * dx + dy * dy + dz * dz)
        guard total > 0.001 else {
            parent.childNodes.forEach { $0.removeFromParentNode() }
            return parent
        }
        let ux = dx / total, uy = dy / total, uz = dz / total
        let stride = dash + gap
        // Table placement merges every dash into one clipped geometry (DR-296:
        // shorter dashes ×2.4 the segment count; one node per line keeps the
        // scene graph flat). Spatial placement keeps one cylinder per dash.
        let tableSurface = placement == .table ? loadedAssistSurface() : nil
        if tableSurface == nil { parent.childNodes.forEach { $0.removeFromParentNode() } }
        var merged: [SCNVector3] = []
        var t: Float = 0
        while t < total {
            let segLen = min(dash, total - t)
            guard segLen > 0.001 else { break }
            let a = SCNVector3(start.x + ux * t, start.y + uy * t, start.z + uz * t)
            let b = SCNVector3(start.x + ux * (t + segLen),
                               start.y + uy * (t + segLen),
                               start.z + uz * (t + segLen))
            if let tableSurface {
                merged += tableRibbonVertices(from: a, to: b, radius: radius, surface: tableSurface)
            } else {
                parent.addChildNode(makeSegment(from: a, to: b, color: color, radius: radius))
            }
            t += stride
        }
        if !merged.isEmpty {
            let child = makeTableAssistNode(vertices: merged, color: color, layer: layer, reusing: reusable)
            if child.parent !== parent { parent.addChildNode(child) }
        } else if tableSurface != nil {
            reusable?.geometry = nil
        }
        if parent.parent !== visualizationRootNode { visualizationRootNode.addChildNode(parent) }
        return parent
    }

    /// 不挂载到 root 的单段圆柱，供 `addDashedLine` 组装。
    private func makeSegment(from start: SCNVector3, to end: SCNVector3,
                             color: UIColor, radius: Float) -> SCNNode {
        let dx = end.x - start.x, dy = end.y - start.y, dz = end.z - start.z
        let length = sqrtf(dx * dx + dy * dy + dz * dz)
        let cylinder = SCNCylinder(radius: CGFloat(radius), height: CGFloat(max(length, 0.0005)))
        let material = SCNMaterial()
        material.diffuse.contents = color
        material.lightingModel = .constant
        cylinder.materials = [material]
        let node = SCNNode(geometry: cylinder)
        node.castsShadow = false
        node.position = SCNVector3((start.x + end.x) / 2, (start.y + end.y) / 2, (start.z + end.z) / 2)
        node.look(at: SCNVector3(end.x, end.y, end.z), up: rootNode.worldUp,
                  localFront: SCNVector3(0, 1, 0))
        return node
    }

    // MARK: - Trajectory polylines（线语言 v2，问题集合条 12）

    /// 沿折线按**弧长**铺虚线：真实轨迹采样点很密，逐段 `addDashedLine` 会退化成实线；
    /// 这里按整数周期索引遍历 on 段再与折线段求交（FL-024 教训：浮点相位累积推进会因
    /// Float 精度下 step 下溢为 0 导致主线程死循环；整数索引循环有界，必然终止）。
    func addDashedPolyline(_ pts: [SCNVector3], color: UIColor,
                           radius: Float? = nil,
                           dash: Float = TrajectoryStyle.mainDash,
                           gap: Float = TrajectoryStyle.mainGap,
                           placement: AssistLinePlacement = .spatial,
                           into nodes: inout [SCNNode]) {
        guard pts.count >= 2, dash > 1e-4, gap > 1e-4 else { return }
        let radius = radius ?? trajectoryWidths.mainRadius
        let period = dash + gap
        var arc: Float = 0
        func lerp(_ a: SCNVector3, _ b: SCNVector3, _ t: Float) -> SCNVector3 {
            SCNVector3(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t)
        }
        // Table placement: all dashes of the polyline become one clipped geometry (DR-296).
        let tableSurface = placement == .table ? loadedAssistSurface() : nil
        var merged: [SCNVector3] = []
        for i in 0..<(pts.count - 1) {
            let a = pts[i], b = pts[i + 1]
            let horizontal = AngleSceneCalculator.horizontalDistance(a, b)
            let len = placement == .table ? horizontal : hypot(horizontal, b.y - a.y)
            guard len > 1e-6 else { continue }
            let firstK = Int((arc / period).rounded(.down))
            let lastK = Int(((arc + len) / period).rounded(.down))
            for k in firstK...lastK {
                let onStart = Float(k) * period
                let s = max(onStart, arc)
                let e = min(onStart + dash, arc + len)
                guard e - s > 1e-4 else { continue }
                let from = lerp(a, b, (s - arc) / len), to = lerp(a, b, (e - arc) / len)
                if let tableSurface {
                    merged += tableRibbonVertices(from: from, to: to, radius: radius, surface: tableSurface)
                } else {
                    nodes.append(addLine(from: from, to: to, color: color, radius: radius, placement: placement))
                }
            }
            arc += len
        }
        if !merged.isEmpty {
            let node = makeTableAssistNode(vertices: merged, color: color, layer: .route)
            rootNode.addChildNode(node)
            nodes.append(node)
        }
    }


}
