import UIKit
import SceneKit
import Metal
import QuartzCore

// The temporary table remains a native SCNView. Both surfaces accept local UIKit points.
@MainActor protocol Projection38: AnyObject {
    var scene:SCNScene? {get}
    var pointOfView:SCNNode? {get}
    func projectPoint(_ point:SCNVector3) -> SCNVector3
    func unprojectPoint(_ point:SCNVector3) -> SCNVector3
}
extension SCNView: Projection38 {}
typealias Plane38 = UIView & Projection38

class Host38:UIView, Projection38 {
    override class var layerClass:AnyClass { CAMetalLayer.self }
    let device:MTLDevice? = MTLCreateSystemDefaultDevice()
    private(set) lazy var core = Draw38(device!)
    var metal:CAMetalLayer { layer as! CAMetalLayer }
    var colorPixelFormat:MTLPixelFormat { metal.pixelFormat }
    var scene:SCNScene? {
        get {core.renderer.scene}
        set {core.renderer.scene=newValue}
    }
    var pointOfView:SCNNode? {
        get {core.renderer.pointOfView}
        set {core.renderer.pointOfView=newValue}
    }
    var delegate:SCNSceneRendererDelegate? {
        get {core.renderer.delegate}
        set {core.renderer.delegate=newValue}
    }
    var isJitteringEnabled:Bool {core.renderer.isJitteringEnabled}
    var sceneTime:TimeInterval {core.renderer.sceneTime}
    var autoenablesDefaultLighting:Bool {core.renderer.autoenablesDefaultLighting}
    var allowsCameraControl:Bool { get {false} set {precondition(!newValue)} }
    var antialiasingMode:SCNAntialiasingMode = .multisampling4X {
        didSet {precondition(antialiasingMode == .multisampling4X)}
    }
    var preferredFramesPerSecond=60
    var rendersContinuously:Bool { get {false} set {precondition(!newValue)} }
    var isPlaying=false {
        didSet {
            guard isPlaying != oldValue else {return}
            core.renderer.isPlaying=isPlaying
            if trace { LampMotion.shared.log(["k":"active36","t":CACurrentMediaTime(),"value":isPlaying]) }
            if isPlaying { sinceWake=0 }
        }
    }
    var trace=false
    private var sinceWake=0
    private var serial=0
    override init(frame:CGRect) {
        super.init(frame:frame)
        metal.device=device
        metal.pixelFormat = .bgra8Unorm_srgb
        metal.colorspace=CGColorSpace(name:CGColorSpace.sRGB)
        metal.framebufferOnly=true
        isOpaque=true
    }
    required init?(coder:NSCoder) { fatalError("No storyboard") }
    override func didMoveToWindow() {
        super.didMoveToWindow()
        if let window {contentScaleFactor=window.screen.scale}
        resize38()
    }
    private func resize38() {
        let size=CGSize(width:(bounds.width*contentScaleFactor).rounded(),height:(bounds.height*contentScaleFactor).rounded())
        if size.width>0 && size.height>0 && size != metal.drawableSize {metal.drawableSize=size}
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        resize38()
    }
    func issue38(_ target:Double) {
        guard window != nil, bounds.width>0, bounds.height>0, scene != nil, pointOfView != nil else {return}
        resize38()
        sinceWake+=1
        serial+=1
        let issued=CACurrentMediaTime()
        let id=serial
        if trace {LampMotion.shared.log(["k":"issued","seq":id,"t":issued,"wakeIndex":sinceWake,"target":target])}
        core.issue(metal,id,issued,target,trace,sinceWake)
    }
    func projectPoint(_ point:SCNVector3)->SCNVector3 {
        let p=core.renderer.projectPoint(point)
        return local38(p,Float(bounds.height),Float(contentScaleFactor))
    }
    private func pixels(_ p:CGPoint)->CGPoint {
        CGPoint(x:p.x*contentScaleFactor,y:(bounds.height-p.y)*contentScaleFactor)
    }
    func unprojectPoint(_ point:SCNVector3)->SCNVector3 {
        let px=pixels(CGPoint(x:CGFloat(point.x),y:CGFloat(point.y)))
        return core.renderer.unprojectPoint(SCNVector3(Float(px.x),Float(px.y),point.z))
    }
    func hitTest(_ point:CGPoint,options:[SCNHitTestOption:Any]?)->[SCNHitTestResult] {
        core.renderer.hitTest(pixels(point),options:options)
    }
}

func local38(_ p:SCNVector3,_ h:Float,_ scale:Float)->SCNVector3 {
    SCNVector3(p.x/scale,h-p.y/scale,p.z)
}

// One serial command encoder. Each active page tick schedules exactly one draw.
// The only blocking layer call precedes any renderer access on this queue.
final class Draw38:@unchecked Sendable {
    let renderer:SCNRenderer
    let device:MTLDevice
    let commands:MTLCommandQueue
    let queue=DispatchQueue(label:"daily38",qos:.userInteractive)
    var targets:(MTLTexture,MTLTexture)?
    init(_ d:MTLDevice) {
        device=d
        renderer=SCNRenderer(device:d,options:nil)
        commands=d.makeCommandQueue()!
    }
    func issue(_ layer:CAMetalLayer,_ id:Int,_ issued:Double,_ target:Double,_ trace:Bool,_ index:Int) {
        queue.async { [self] in
            autoreleasepool { draw(layer,id,issued,target,trace,index) }
        }
    }
    private func attachments(_ dest:MTLTexture)->(MTLTexture,MTLTexture)? {
        if let pair=targets, pair.0.width==dest.width,pair.0.height==dest.height,pair.0.pixelFormat==dest.pixelFormat {return pair}
        let td=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:dest.pixelFormat,width:dest.width,height:dest.height,mipmapped:false)
        td.textureType = .type2DMultisample
        td.sampleCount=4
        td.usage = .renderTarget
        td.storageMode = .memoryless
        guard let color=device.makeTexture(descriptor:td) else {return nil}
        td.pixelFormat = .depth32Float_stencil8
        guard let depth=device.makeTexture(descriptor:td) else {return nil}
        targets=(color,depth)
        return targets
    }
    private func draw(_ layer:CAMetalLayer,_ id:Int,_ issued:Double,_ target:Double,_ trace:Bool,_ index:Int) {
        let rec=LampMotion.shared
        let t=CACurrentMediaTime()
        guard let d=layer.nextDrawable() else {rec.log(["k":"failed","t":t,"seq":id,"why":"drawable"]);return}
        let end=CACurrentMediaTime()
        guard let (ms,depth)=attachments(d.texture),let cmd=commands.makeCommandBuffer() else {
            rec.log(["k":"failed","t":t,"seq":id,"why":"resources"]);return
        }
        if trace {
            d.addPresentedHandler { obj in
                rec.log(["k":"on","custom":true,"j":id,"t":obj.presentedTime,"callback":CACurrentMediaTime()])
            }
            rec.log(["k":"get","custom":true,"j":id,"t":t,"end":end,"main":Thread.isMainThread,
                     "w":d.texture.width,"h":d.texture.height,"format":d.texture.pixelFormat.rawValue,
                     "samples":ms.sampleCount,"colorBytes":ms.allocatedSize,"depthBytes":depth.allocatedSize,
                     "colorStorage":ms.storageMode.rawValue,"depthStorage":depth.storageMode.rawValue,
                     "drawable":d.drawableID,"texture":String(describing:ObjectIdentifier(d.texture))])
        }
        let pass=MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture=ms
        pass.colorAttachments[0].resolveTexture=d.texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .multisampleResolve
        pass.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,1)
        pass.depthAttachment.texture=depth
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare
        pass.stencilAttachment.texture=depth
        pass.stencilAttachment.loadAction = .clear
        pass.stencilAttachment.storeAction = .dontCare
        let start=CACurrentMediaTime()
        renderer.render(atTime:start,viewport:CGRect(x:0,y:0,width:ms.width,height:ms.height),commandBuffer:cmd,passDescriptor:pass)
        let encoded=CACurrentMediaTime()
        cmd.addCompletedHandler { buf in
            if trace || buf.status != .completed {
                rec.log(["k":trace ? "gpu":"failed","seq":id,"t":buf.gpuStartTime,"end":buf.gpuEndTime,
                         "status":buf.status.rawValue,"error":buf.error?.localizedDescription ?? ""])
            }
        }
        cmd.present(d)
        cmd.commit()
        if trace {
            rec.log(["k":"submit","t":t,"seq":id,"target":target,"issued":issued,"start":start,"encoded":encoded,"end":CACurrentMediaTime()])
            if index<=4 {capture38(renderer,id,index)}
        }
    }
}
