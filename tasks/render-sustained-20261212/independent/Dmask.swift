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
    for (key,i) in [("yaw",0),("edge",0)] {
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
        owner.geometry=body; cloth.renderingOrder = -1; owner.addChildNode(cloth)
        let lights=s.scene.rootNode.childNodes.compactMap{$0.light}
        let powers=lights.map{$0.intensity}, original=cloth.geometry!.firstMaterial!
        let pure=SCNMaterial()
        pure.diffuse.contents=NSColor(white:0.35,alpha:1)
        pure.isDoubleSided=true
        pure.shaderModifiers=original.shaderModifiers?.filter{$0.key == .geometry}
        for test in ["W30","lambert","pbr"] {
            pure.lightingModel=test=="lambert" ? .lambert : .physicallyBased
            cloth.geometry!.firstMaterial=test=="W30" ? original:pure
            cloth.categoryBitMask=4096
            func set(_ m:Int,_ on:Bool)throws->Data {
                for (l,p) in zip(lights,powers){l.categoryBitMask=m;l.intensity=on ? p:0}
                SCNTransaction.flush()
                _=try t.batch(2)
                return try take()
            }
            let base=try set(-1,true)
            let exclude=try set(1,true)
            let dark=try set(-1,false)
            let allOut=try set(0,true)
            let restore=try set(-1,true)
            try need(restore==base,"restore")
            rows.append(["key":key,"material":test,"mask":difference(base,exclude),
                         "allOut":difference(base,allOut),"off":difference(base,dark),"maskVsOff":difference(allOut,dark)])
        }
        cloth.geometry!.firstMaterial=original
        cloth.removeFromParentNode();owner.geometry=g
    }
    try write(["frames":rows],"audit.json")
}
