// Isolated V028 teaching look tests. Reuse the app's actual style switches and pipe nodes.
import UIKit
import simd

@MainActor
final class V028CaptureTests: XCTestCase {
    func testCapture() async throws {
        let env=ProcessInfo.processInfo.environment
        let root=URL(fileURLWithPath:try XCTUnwrap(env["V028_DIRECTORY"] ?? env["TEST_RUNNER_V028_DIRECTORY"]))
        let job=Job(60,30,100,20,0,0)
        let input=job.input()
        let scene=AngleTrainingScene()
        scene.setupScene()
        scene.setupVisualizationNodes()
        scene.setCameraMode(.perspective3D,animated:false)
        XCTAssertTrue(scene.applyTableStyle(.charcoal,showsSights:true))
        XCTAssertTrue(scene.applyClothColor(.green))
        let stick=try XCTUnwrap(scene.cueStick)
        XCTAssertTrue(stick.applyStyle(.inkDragon))
        scene.hideAllBalls()
        scene.hideAllVisualization()
        scene.showBall(key:"_8",scenePosition:input.targetBall)
        scene.setCurrentTargetNumber(8)
        scene.showBall(key:PositionPlayBall.cueKey,scenePosition:input.cueBall)
        scene.setCueBallHomeOrientation(simd_quatf(angle:0,axis:SIMD3<Float>(0,1,0)))
        let white=try XCTUnwrap(scene.cueBallNode)
        let black=try XCTUnwrap(scene.allBallNodes["_8"])
        let c=white.position,t=black.position
        let p=AC.effectivePocketAimPoint(targetBall:t,pocketIndex:input.pocketIndex,surfaceY:scene.surfaceY)
        let g=AC.ghostBallPosition(targetBall:t,pocket:p,ballRadius:BallPhysics.radius)
        let ghost=try XCTUnwrap(scene.ghostBallNode)
        let a=SIMD3<Float>(c),b=SIMD3<Float>(t),h=SIMD3<Float>(g)
        let dir=simd_normalize(h-a),up=SIMD3<Float>(0,1,0)
        let side=simd_cross(dir,up)
        XCTAssertEqual(simd_distance(a,b),0.60,accuracy:0.000001)
        XCTAssertEqual(simd_distance(h,b),BallPhysics.diameter,accuracy:0.000001)
        let pipe=AngleDynamicAssistOverlay()
        pipe.attach(to:scene)
        pipe.update(cue:c,ghost:g,pocket:p)
        let camera=SCNCamera()
        camera.projectionDirection = .vertical
        camera.usesOrthographicProjection=false
        camera.zNear=0.005
        camera.zFar=100
        camera.wantsExposureAdaptation=false
        let node=SCNNode()
        node.camera=camera
        scene.rootNode.addChildNode(node)
        let renderer=SCNRenderer(device:nil,options:nil)
        renderer.scene=scene
        renderer.pointOfView=node
        renderer.autoenablesDefaultLighting=false
        renderer.delegate=scene.contactOcclusion
        let size=CGSize(width:1920,height:1080)
        let bed=a-up*BallPhysics.radius
        let focus=(b+h)*0.5
        let detail=focus-dir*0.055+up*0.165+side*0.23
        let cameras:[(String,SIMD3<Float>,SIMD3<Float>,CGFloat)]=[
            ("detail",detail,focus,31),
            ("third",bed-dir*1.65+up*1.10,bed,44),
            ("eye",bed-dir*0.90+up*0.18,(a+h)*0.5,26)]
        var records=[Row]()
        for (name,eye,look,lens) in cameras {
            if name=="detail" { scene.hideCueStick() }
            else { scene.updateCueStick(cueBallPosition:c,aimDirection:SCNVector3(dir),updatesCamera:false) }
            node.simdPosition=eye
            node.look(at:SCNVector3(look),up:SCNVector3(up),localFront:SCNVector3(0,0,-1))
            camera.fieldOfView=lens
            let pose=node.simdTransform
            let states:[GhostBallStyle]=[.none,.default,.init(ring:false,sphere:true),.init(ring:true,sphere:true)]
            for layer in ["clean","lines","pipes"] {
                let lines=layer=="lines"
                scene.updateVisualization(cueBall:c,targetBall:t,pocket:p,showAngleAnnotations:false,
                    showOverlapMarkers:false,showLineLabels:false,showStrikeLine:lines,showPocketLine:lines,
                    showDiagramAngle:lines,showGhostBall:true)
                pipe.setVisibility(aim:layer=="pipes",pot:layer=="pipes")
                XCTAssertEqual(pipe.root.isHidden,layer != "pipes")
                for (index,style) in states.enumerated() {
                    scene.ghostBallStyle=style
                    SCNTransaction.flush()
                    let id="\(name)-\(layer)-\(index)"
                    try autoreleasepool {
                        if records.isEmpty { for _ in 0..<3 { _=renderer.snapshot(atTime:0,with:size,antialiasingMode:.multisampling4X) } }
                        let photo=renderer.snapshot(atTime:0,with:size,antialiasingMode:.multisampling4X)
                        try XCTUnwrap(photo.pngData()).write(to:root.appendingPathComponent(id+".png"))
                    }
                    XCTAssertFalse(ghost.isHidden)
                    XCTAssertFalse(scene.ghostRingNodes.isEmpty)
                    XCTAssertTrue(scene.ghostRingNodes.allSatisfy { $0.isHidden != style.ring })
                    XCTAssertEqual(scene.ghostSphereNode?.isHidden ?? true,!style.sphere)
                    XCTAssertEqual(white.simdPosition,a)
                    XCTAssertEqual(black.simdPosition,b)
                    XCTAssertEqual(ghost.simdPosition,h)
                    XCTAssertEqual(node.simdTransform,pose)
                    XCTAssertFalse(camera.usesOrthographicProjection)
                    let pix=renderer.projectPoint(g)
                    let row:Row=["name":id,"ring":style.ring,"sphere":style.sphere,"style":style.summary,
                                 "eye":[eye.x,eye.y,eye.z],"focus":[look.x,look.y,look.z],"fov":lens,"ortho":false,
                                 "up":[0,1,0],"pixel":[pix.x,1080-pix.y]]
                    records.append(row)
                }
                await Task.yield()
            }
        }
        let manifest:Row=["id":job.id,"C":xz(c),"T":xz(t),"G":[g.x,g.y,g.z],"P":xz(p),"shots":records]
        try encoded(manifest).write(to:root.appendingPathComponent("ghosts.json"))
        renderer.scene=nil
    }
}
