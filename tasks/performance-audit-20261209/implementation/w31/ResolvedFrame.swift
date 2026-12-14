// This file is inserted into the archived scene fixture by resolved-frame.py.
// A real CAMetalLayer receives the completed color by blit. No frame is presented.
final class HoldOutput: NSObject, SCNSceneRendererDelegate {
    var mode = "none"
    let started=DispatchSemaphore(value:0)
    let completed=DispatchSemaphore(value:0)
    var blockedMS=0.0
    let layer=CAMetalLayer()
    var image: Data?
    var copyTime=0.0
    func hold() {
        let stamp=CACurrentMediaTime()
        started.signal()
        Thread.sleep(forTimeInterval:0.036)
        blockedMS=(CACurrentMediaTime()-stamp)*1000
    }
    func renderer(_ renderer: SCNSceneRenderer, willRenderScene scene: SCNScene, atTime time: TimeInterval) {
        if mode=="inside" {hold()}
    }
    func outputFrame(_ target:Target) throws {
        _=try target.frame()
        if mode=="resolved" {hold()}
        let drawable=try unwrap(layer.nextDrawable(),"no drawable")
        let texture=drawable.texture
        try need(texture.width==width && texture.height==height && texture.pixelFormat==target.color.pixelFormat,"size or format mismatch")
        let q=target.queue
        let copy=try unwrap(q.makeCommandBuffer(),"missing copy command")
        let e=try unwrap(copy.makeBlitCommandEncoder(),"missing blit")
        e.copy(from:target.color,to:texture)
        e.endEncoding()
        copy.commit();copy.waitUntilCompleted();try done(copy)
        copyTime=(copy.gpuEndTime-copy.gpuStartTime)*1000
        let read=try unwrap(q.makeCommandBuffer(),"missing readback")
        let b=try unwrap(read.makeBlitCommandEncoder(),"missing readback encoder")
        b.copy(from:texture,sourceSlice:0,sourceLevel:0,sourceOrigin:MTLOrigin(x:0,y:0,z:0),sourceSize:MTLSize(width:width,height:height,depth:1),to:target.staging,destinationOffset:0,destinationBytesPerRow:target.strideBytes,destinationBytesPerImage:target.strideBytes*height)
        b.endEncoding();read.commit();read.waitUntilCompleted();try done(read)
        var data=Data()
        for y in 0..<height {data.append(target.staging.contents().advanced(by:y*target.strideBytes).assumingMemoryBound(to:UInt8.self),count:width*4)}
        image=data
    }
}
setbuf(stdout,nil)
let s=try makeScene(package)
let target=try Target(s.renderer,width,height)
let source=try variant("W30","base")
configure(s)
for m in s.mats {
    for (key,texture) in maps where source.contains(key) {
        m.setValue(SCNMaterialProperty(contents:texture),forKey:key)
    }
}
install(s,source)
let probe=HoldOutput()
probe.layer.device=device
probe.layer.framebufferOnly=false
probe.layer.pixelFormat = .bgra8Unorm_srgb
probe.layer.drawableSize=CGSize(width:width,height:height)
CATransaction.flush()
s.renderer.delegate=probe
func pose(_ move:Bool,_ k:Int) {
    var transform=cameraWorld
    if move {transform.columns.3.x += 0.06}
    SCNTransaction.begin();SCNTransaction.disableActions=true
    s.eye.simdTransform=transform
    SCNTransaction.commit()
    _=state(s,k)
}
func shot(_ move:Bool,_ k:Int)throws->Data {
    pose(move,k)
    _=try target.frame()
    return try target.read()
}
let table=s.table
func local(_ x:Double,_ y:Double)->SCNVector3 {table.convertPosition(SCNVector3(x,y,0),from:nil)}
let a=local(-0.9,1.08),b=local(0,0.828575),c=local(0,1),d=local(0,0.6)
func intersects(_ x:SCNVector3,_ y:SCNVector3)->Bool {
    table.hitTestWithSegment(from:x,to:y,options:[SCNHitTestOption.backFaceCulling.rawValue:false,SCNHitTestOption.ignoreHiddenNodes.rawValue:true]).contains{$0.node.opacity>0.001 && !$0.node.isHidden}
}
pose(false,0)
_=try s.renderer.prepare(s.scene,shouldAbortBlock:nil)
_=try target.batch(4)
try need(!intersects(a,b) && intersects(c,d),"query controls")
let next=try shot(true,3)
let home=try shot(false,0)
let ballOnly=try shot(false,3)
let cameraOnly=try shot(true,0)
try need(Set([sha(home),sha(next),sha(cameraOnly),sha(ballOnly)]).count==4,"independent inputs must change output")
print("controls",sha(home),sha(next),sha(ballOnly),sha(cameraOnly),"resolve",target.color.allocatedSize)
var rows=[[String:Any]]()
for mode in ["inside","resolved"] {
    let control=try shot(false,0)
    try need(control==home,"initial state not reproducible")
    probe.mode=mode
    probe.image=nil
    DispatchQueue.global(qos:.userInitiated).async {
        do {try autoreleasepool{try probe.outputFrame(target)}} catch {print("render failed",error)}
        probe.completed.signal()
    }
    try need(probe.started.wait(timeout:.now()+4) == .success,"no hold")
    let start=CACurrentMediaTime()
    for _ in 0..<4 {try need(!intersects(a,b),"miss changed")}
    let queried=CACurrentMediaTime()
    pose(true,3)
    let end=CACurrentMediaTime()
    try need(probe.completed.wait(timeout:.now()+4) == .success,"render timeout")
    probe.mode="none"
    let delivered=try unwrap(probe.image,"no drawable pixels")
    let original=try target.read()
    _=try target.frame()
    let nextFrame=try target.read()
    let row:[String:Any]=["mode":mode,"blockedMS":probe.blockedMS,"queryMS":(queried-start)*1000,"changeMS":(end-queried)*1000,"totalMS":(end-start)*1000,"copyGPU":probe.copyTime,"resolved":sha(original),"delivered":sha(delivered),"next":sha(nextFrame)]
    rows.append(row)
    try write(rows,"resolved.json")
    print(mode,"query",(queried-start)*1000,"main",(end-start)*1000,"current",delivered==home,"next",nextFrame==next)
    try need(original==home && delivered==home && nextFrame==next,"a frame changed")
}
