final class Hook:NSObject,SCNNodeRendererDelegate {
    let pipeline: MTLRenderPipelineState
    let depth,always: MTLDepthStencilState
    var marker:Float=0
    var force=false; var sampleMask:UInt32=15
    init(_ d:MTLDevice, reversed:Bool) throws {
        let lib=try d.makeLibrary(source:"""
        #include <metal_stdlib>
        using namespace metal;
        vertex float4 testV(uint id [[vertex_id]], constant float4x4& m [[buffer(0)]],constant float& y [[buffer(1)]]) {
            return m * float4((id&1)?1.15:-1.15,y,(id&2)?.54:-.54,1.);
        }
        struct F {float4 col [[color(0)]];uint coverage [[sample_mask]];}; fragment F testF(constant uint& mask [[buffer(0)]]) {return {float4(1,0,1,1),mask};}
        """,options:nil)
        let pd=MTLRenderPipelineDescriptor()
        pd.colorAttachments[0].pixelFormat = .rgba16Float
        pd.depthAttachmentPixelFormat = .depth32Float
        pd.rasterSampleCount=4
        pd.vertexFunction=lib.makeFunction(name:"testV")
        pd.fragmentFunction=lib.makeFunction(name:"testF")
        pipeline=try d.makeRenderPipelineState(descriptor:pd)
        let dd=MTLDepthStencilDescriptor()
        dd.depthCompareFunction = reversed ? .greaterEqual : .lessEqual
        dd.isDepthWriteEnabled=false
        depth=d.makeDepthStencilState(descriptor:dd)!
        dd.depthCompareFunction = .always
        always=d.makeDepthStencilState(descriptor:dd)!
        super.init()
    }
    var entries=[[String:Any]]()
    func renderNode(_ node:SCNNode, renderer r:SCNRenderer, arguments args:[String:Any]) {
        let p=r.currentRenderPassDescriptor
        let e=r.currentRenderCommandEncoder
        e?.insertDebugSignpost("Diagnostic hook")
        if marker != 0 {
            precondition(p.colorAttachments[0].texture?.pixelFormat == .rgba16Float && p.depthAttachment.texture?.pixelFormat == .depth32Float && p.colorAttachments[0].texture?.sampleCount == 4 && p.stencilAttachment.texture == nil)
            var m=simd_float4x4((args[SCNModelViewProjectionTransform] as! NSValue).scnMatrix4Value)
            var level=marker
            let enc=e!
            enc.setRenderPipelineState(pipeline)
            enc.setDepthStencilState(force ? always:depth)
            enc.setCullMode(.none)
            var mask=sampleMask;enc.setFragmentBytes(&mask,length:4,index:0)
            enc.setVertexBytes(&m,length:64,index:0)
            enc.setVertexBytes(&level,length:4,index:1)
            enc.drawPrimitives(type:.triangleStrip,vertexStart:0,vertexCount:4)
        }
        entries.append(["reverseZ":r.usesReverseZ,"encoder":e != nil, "arguments":args.keys.sorted(),
          "color":p.colorAttachments[0].texture?.pixelFormat.rawValue ?? 0,
          "samples":p.colorAttachments[0].texture?.sampleCount ?? 0,
          "width":p.colorAttachments[0].texture?.width ?? 0,
          "depth":p.depthAttachment.texture?.pixelFormat.rawValue ?? 0,
          "stencil":p.stencilAttachment.texture?.pixelFormat.rawValue ?? 0])
    }
}
func experiment() throws {
    let f=try Fixture("W30"), s=f.scene
    let t=try Target(s.renderer,width,height,transient:true)
    let balls=try (0..<16).map{try unwrap(s.scene.rootNode.childNode(withName:"motionBall"+String($0),recursively:false),"ball")}
    var meshes=[SCNNode]()
    s.table.enumerateHierarchy{ n,_ in
        if n.geometry?.materials.contains(where:{$0.name=="TaiNi"}) == true {meshes.append(n)}
    }
    try need(meshes.count==1 && s.mats.count==1,"one owner")
    let owner=meshes[0], g=owner.geometry!
    let ids=g.elements.indices.filter{g.materials[$0].name=="TaiNi"}
    let rest=g.elements.indices.filter{!ids.contains($0)}
    try need(ids.count==1 && rest.count==8 && g.materials.count==9,"material partition")
    func subset(_ indices:[Int])->SCNGeometry {
        let sub=SCNGeometry(sources:g.sources,elements:indices.map{g.elements[$0]},sourceChannels:g.geometrySourceChannels)
        sub.materials=indices.map{g.materials[$0]}
        return sub
    }
    let body=subset(rest), cloth=SCNNode(geometry:subset(ids)), probe=SCNNode(), hook=try Hook(device,reversed:s.renderer.usesReverseZ)
    probe.rendererDelegate=hook
    probe.renderingOrder=1
    axisIndex.enabled=false
    install(s,f.sources[0])
    var rows=[[String:Any]]()
    for (key,i) in [("yaw",0),("yaw",9),("roll",6),("spread",4),("fade",8),("edge",0),("high",0)] {
        let state=State(key,i)
        let data=try Data(contentsOf:output.appendingPathComponent("W30-"+key+".json"))
        let row=((try JSONSerialization.jsonObject(with:data) as! [String:Any])["frames"] as! [[String:Any]])[i]
        try need(state.digest==row["input"] as? String,"input")
        show(f,balls,state)
        func take() throws -> Data {
            SCNTransaction.flush()
            _=try t.frame()
            try need(s.eye.simdTransform==state.camera,"pose")
            return try t.read()
        }
        _=try t.batch(2)
        let orig=try take()
        let lights=s.scene.rootNode.childNodes.compactMap{$0.light}
        let old=lights.map{$0.categoryBitMask}, c=owner.categoryBitMask
        let unique=1<<12
        try need(c & unique == 0 && c != 0,"mask")
        s.scene.rootNode.addChildNode(probe)
        func coverage(_ base:Data)throws->[[String:Any]]{
            var values=[[String:Any]]()
            hook.marker=0.799
            for mask:UInt32 in [1,2,4,8] {
                hook.sampleMask=mask
                let current=try take()
                let dif=difference(base,current)
                var locations=[[Int]]()
                if dif["changedPixels"]! < 50 {
                    current.withUnsafeBytes{ (ptr:UnsafeRawBufferPointer) in
                        base.withUnsafeBytes{ (ref:UnsafeRawBufferPointer) in
                            for k in stride(from:0,to:current.count,by:4) where ptr.loadUnaligned(fromByteOffset:k,as:UInt32.self) != ref.loadUnaligned(fromByteOffset:k,as:UInt32.self){
                                locations.append([k/4%width,k/4/width])
                            }
                        }
                    }
                }
                values.append(["mask":Int(mask),"diff":dif,"xy":locations])
            }
            hook.sampleMask=15; hook.marker=0
            return values
        }
        let before=try coverage(orig)
        owner.geometry=body; cloth.renderingOrder = -1; owner.addChildNode(cloth)
        let split=try take()
        let after=try coverage(split)
        cloth.categoryBitMask=unique
        let renamed=try take()
        for l in lights {l.categoryBitMask=c}
        let masked=try take()
        let filtered=try coverage(masked)
        owner.categoryBitMask=unique
        let negative=try take()
        owner.categoryBitMask=c
        cloth.isHidden=true
        let absent=try take()
        let check=try coverage(absent)
        cloth.isHidden=false
        for (l,m) in zip(lights,old) {l.categoryBitMask=m}
        cloth.categoryBitMask=1
        cloth.removeFromParentNode();owner.geometry=g
        probe.removeFromParentNode()
        let restore=try take()
        try need(restore==orig,"restore")
        rows.append(["key":key,"i":i,"input":state.digest,"base":sha(orig),"archived":sha(orig)==row["a"] as? String,
            "split":difference(orig,split),"category":difference(split,renamed),"mask":difference(renamed,masked),
            "full":difference(orig,masked),"control":difference(masked,negative),"hide":difference(masked,absent),
            "before":before,"after":after,"filtered":filtered,"absent":check,"old":old,"categoryBit":c])
        try write(["frames":rows,"device":device.name,"alignment":s.alignment],"audit.json")
    }
    withExtendedLifetime(hook){}
}
