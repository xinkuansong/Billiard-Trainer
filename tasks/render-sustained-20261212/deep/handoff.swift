final class Hook:NSObject,SCNNodeRendererDelegate {
    let pipeline: MTLRenderPipelineState
    let depth,always: MTLDepthStencilState
    var marker:Float=0
    var force=false
    init(_ d:MTLDevice, reversed:Bool) throws {
        let lib=try d.makeLibrary(source:"""
        #include <metal_stdlib>
        using namespace metal;
        vertex float4 testV(uint id [[vertex_id]], constant float4x4& m [[buffer(0)]],constant float& y [[buffer(1)]]) {
            return m * float4((id&1)?1.15:-1.15,y,(id&2)?.54:-.54,1.);
        }
        fragment float4 testF() {return float4(1,0,1,1);}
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
        s.scene.rootNode.addChildNode(probe)
        let n=hook.entries.count
        let justHook=try take()
        let calls=hook.entries.count-n
        hook.marker=0.801
        let above=try take()
        hook.force=true
        let forced=try take()
        hook.force=false
        hook.marker=0.799
        let below=try take()
        hook.marker=0.801
        show(f,balls,state,true)
        let bare=try take()
        hook.force=true
        let bareForced=try take()
        hook.force=false
        show(f,balls,state)
        hook.marker=0
        let noMarker=try take()
        probe.removeFromParentNode()
        owner.geometry=body
        owner.addChildNode(cloth)
        let split=try take()
        cloth.renderingOrder = -1
        let early=try take()
        cloth.renderingOrder = 1
        let late=try take()
        cloth.renderingOrder = 0
        cloth.removeFromParentNode()
        owner.geometry=g
        let restore=try take()
        try need(restore==orig && noMarker==justHook && calls==1,"restore or missing hook")
        let diagnostic:[String:Any]=["hookOnly":difference(orig,justHook),"above":difference(justHook,above),
            "below":difference(justHook,below),"forced":difference(above,forced),
            "ballsDepth":difference(above,bare),"ballsForced":difference(forced,bareForced)]
        if key=="yaw" && i==0 {
            try above.write(to:output.appendingPathComponent("above.bgra"))
            try orig.write(to:output.appendingPathComponent("orig.bgra"))
        }
        rows.append(["key":key,"i":i,"balls":state.values.filter{$0.w>0}.count,"input":state.digest,
            "baseline":sha(orig),"archived":sha(orig)==row["a"] as? String,"split":sha(split),
            "recovered":sha(restore),"diff":difference(orig,split),"diag":diagnostic,
            "early":difference(orig,early),"late":difference(orig,late),
            "delta":residual(orig,split),"calls":calls])
        try write(["frames":rows,"target":t.bytes,"hook":hook.entries,"device":device.name,
                   "names":g.materials.map{$0.name ?? "?"},"clothFaces":g.elements[ids[0]].primitiveCount,
                   "alignment":s.alignment],"audit.json")
    }
    withExtendedLifetime(hook){}
}
