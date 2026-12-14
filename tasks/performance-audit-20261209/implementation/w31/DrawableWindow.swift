import QuartzCore
import Metal
import CryptoKit
import Foundation
import SceneKit
import simd
setbuf(stdout,nil)
let original=try SCNScene(url:URL(fileURLWithPath:CommandLine.arguments[1]),options:[.checkConsistency:true])
let live=SCNScene()
let table=SCNNode(),container=SCNNode()
table.addChildNode(container)
if SCNMatrix4IsIdentity(original.rootNode.transform) {let prototype=SCNNode(); prototype.simdEulerAngles.x = -Float.pi / 2; container.simdTransform=prototype.simdTransform}
else {container.transform=original.rootNode.transform}
for n in original.rootNode.childNodes {container.addChildNode(n)}
for key in ["QiuGan","BaiQiu"]+(0...15).map({"_\($0)"}) {container.childNode(withName:key,recursively:true)?.removeFromParentNode()}
let bb=table.boundingBox
let hi=SIMD3<Float>(Float(bb.max.x),Float(bb.max.y),Float(bb.max.z))
let lo=SIMD3<Float>(Float(bb.min.x),Float(bb.min.y),Float(bb.min.z))
let scale:Float=((2.54+0.1+0.18)/(hi.x-lo.x)+(1.27+0.1+0.18)/max(hi.z-lo.z,hi.y-lo.y))/2
let y:Float=0.8,r:Float=0.028575
table.simdScale=SIMD3(repeating:scale)
table.simdPosition = .init(-(hi.x+lo.x)*scale/2,y-(hi.y*scale-0.037),-(hi.z+lo.z)*scale/2)
live.rootNode.addChildNode(table)
SCNTransaction.flush()
func now()->Double { CACurrentMediaTime()*1000 }
typealias V=SIMD3<Float>
func local(_ p:V)->SCNVector3 {table.convertPosition(SCNVector3(p.x,p.y,p.z),from:nil)}
func hit(_ a:SCNVector3,_ b:SCNVector3)->Bool {
    let h=table.hitTestWithSegment(from:a,to:b,options:[SCNHitTestOption.backFaceCulling.rawValue:false,SCNHitTestOption.ignoreHiddenNodes.rawValue:true])
    return h.contains{$0.node.opacity>0.001 && !$0.node.isHidden}
}

// A separate resource pool makes the blocking point controllable without changing
// SceneKit's own CAMetalLayer. Both arms render into the same offscreen texture.
final class Pool {
    let layer = CAMetalLayer()
    private var held = [CAMetalDrawable]()
    init(_ device: MTLDevice) {
        layer.device = device
        layer.drawableSize = CGSize(width: 160, height: 100)
        layer.maximumDrawableCount = 3
        layer.allowsNextDrawableTimeout = true
        SCNTransaction.flush()
        CATransaction.flush()
        for _ in 0..<layer.maximumDrawableCount {
            autoreleasepool { held.append(layer.nextDrawable()!) }
        }
    }
    func releaseOne() { held.removeLast() }
}
final class Probe: NSObject, SCNSceneRendererDelegate {
    let started = DispatchSemaphore(value: 0)
    let finished = DispatchSemaphore(value: 0)
    var pool: Pool?
    var inside = false
    var delay = 0
    var wait = 0.0
    var resourceWait = 0.0
    var observedX: Float = -10
    func acquire() {
        guard let pool else { return }
        // A headless layer can recycle before the scheduled release. Explicitly
        // gate resource readiness to test ordering, measuring the real API separately.
        let available = DispatchSemaphore(value: 0)
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + .milliseconds(delay)) {
            pool.releaseOne()
            available.signal()
        }
        let s = now()
        started.signal()
        precondition(available.wait(timeout:.now()+1) == .success)
        let t=now()
        let next = pool.layer.nextDrawable()
        resourceWait=now()-t
        wait = now() - s
        precondition(next != nil)
        withExtendedLifetime(next) {}
    }
    func renderer(_ renderer: SCNSceneRenderer, willRenderScene scene: SCNScene, atTime time: TimeInterval) {
        observedX = renderer.pointOfView!.presentation.simdTransform.columns.3.x
        if inside { acquire() }
    }
}
let dev=MTLCreateSystemDefaultDevice()!
let queue=dev.makeCommandQueue()!
let camera=SCNNode()
camera.camera=SCNCamera()
camera.simdPosition = SIMD3(0,2.8,1)
camera.look(at: SCNVector3(0,0.8,0))
live.rootNode.addChildNode(camera)
let renderer=SCNRenderer(device:dev,options:nil)
let probe=Probe()
renderer.scene=live
renderer.pointOfView=camera
renderer.delegate=probe
renderer.autoenablesDefaultLighting=true
SCNTransaction.flush()
func texture(_ format: MTLPixelFormat, _ mode: MTLStorageMode) -> MTLTexture {
    let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:format,width:320,height:200,mipmapped:false)
    td.usage = [.renderTarget,.shaderRead]; td.storageMode=mode
    return dev.makeTexture(descriptor:td)!
}
let dest=texture(.bgra8Unorm_srgb,.shared)
let depth=texture(.depth32Float_stencil8,.private)
func render() {
    let pass=MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture=dest
    pass.colorAttachments[0].loadAction = .clear
    pass.colorAttachments[0].storeAction = .store
    pass.depthAttachment.texture=depth;pass.depthAttachment.loadAction = .clear
    pass.stencilAttachment.texture=depth;pass.stencilAttachment.loadAction = .clear
    let cmd=queue.makeCommandBuffer()!
    renderer.render(atTime:1,viewport:CGRect(x:0,y:0,width:320,height:200),commandBuffer:cmd,passDescriptor:pass)
    cmd.commit();cmd.waitUntilCompleted()
    precondition(cmd.status == .completed)
}
func sha() -> String {
    var data = Data(count: 320*200*4)
    data.withUnsafeMutableBytes { dest.getBytes($0.baseAddress!,bytesPerRow:320*4,from:MTLRegionMake2D(0,0,320,200),mipmapLevel:0) }
    return SHA256.hash(data:data).map{String(format:"%02x",$0)}.joined()
}
let a=local(.init(-0.9,1.08,0)), b=local(.init(0,y+r,0))
let c=local(.init(0,y+0.2,0)), d=local(.init(0,y-0.2,0))
func write(_ pose:simd_float4x4) {
    SCNTransaction.begin();SCNTransaction.disableActions=true
    camera.simdTransform=pose
    camera.camera?.projectionDirection = .vertical
    camera.camera?.usesOrthographicProjection=false
    SCNTransaction.commit()
}
let home=camera.simdTransform
var shifted=home
shifted.columns.3.x += 0.16
render()
precondition(!hit(a,b) && hit(c,d))
precondition(renderer.prepare(live, shouldAbortBlock:nil))
// Prime both actual transform transitions. Calling write(home) on the initial
// look(at:) pose need not change the node, whereas the measured return does.
write(shifted);render()
print("first-shift",sha(),camera.presentation.simdTransform)
write(home);render()
print("first-return",sha(),camera.presentation.simdTransform)
write(shifted);render()
write(home);render()
let old=sha()
write(shifted);render()
let new=sha()
print("controls",old,new)
precondition(old != new)
for (inside,delay) in [(true,24),(false,24),(false,48),(true,48)] {
    probe.pool=nil
    write(home);render()
    print("home",sha(),camera.presentation.simdTransform.columns.3.x)
    precondition(sha()==old)
    probe.inside=inside;probe.delay=delay;probe.pool=Pool(dev)
    DispatchQueue.global(qos:.userInitiated).async {
        autoreleasepool {
            if !inside {probe.acquire()}
            render()
        }
        probe.finished.signal()
    }
    precondition(probe.started.wait(timeout:.now()+3) == .success)
    let start=now()
    for _ in 0..<4 {precondition(!hit(a,b))}
    let end=now()
    write(shifted)
    let done=now()
    precondition(probe.finished.wait(timeout:.now()+3) == .success)
    let current=sha(), seen=probe.observedX
    probe.pool=nil;render()
    let settled=sha()
    print("inside",inside,"delay",delay,"gatePlusPool",probe.wait,"nextDrawable",probe.resourceWait,"query",end-start,"commit",done-end,"total",done-start,"seenX",seen,"current",current,"settled",settled)
    precondition(probe.wait > Double(delay)-2 && settled==new && (current==new || current==old))
}
