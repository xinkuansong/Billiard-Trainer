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
