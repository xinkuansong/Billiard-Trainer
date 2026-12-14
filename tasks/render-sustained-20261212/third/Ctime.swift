    let owner=probe.parent!
    let m=s.mats[0]
    var mods=m.shaderModifiers!
    mods[.fragment]="#pragma body\n_output.color=float4(_surface.emission.rgb,1.0);"
    m.shaderModifiers=mods
    let d=device,work=path,ev=output
    let start=CACurrentMediaTime()
    // RESOURCES
    let setup=(CACurrentMediaTime()-start)*1000
    let cases=mode=="validate" ? ["base"]:["base","turn","low","high"]
    for pose in cases {
        if probe.parent==nil{owner.addChildNode(probe)}
        s.eye.simdTransform=pose=="low" ? State("edge",0).camera : (pose=="turn" ? State("yaw",9).camera:(pose=="high" ? State("high",0).camera:cameraWorld))
        SCNTransaction.flush()
        t.external=nil
        _=try t.batch(3)
        let live=hook.matrices
        try need(live.count==5,"live")
        probe.removeFromParentNode()
        SCNTransaction.flush()
        var camera=raw.withUnsafeBytes{Array($0.bindMemory(to:simd_float4x4.self))}
        camera[1]=live[4].inverse
        func draw(_ cb:MTLCommandBuffer,_ desc:MTLRenderPassDescriptor) {
            desc.depthAttachment.clearDepth=0
            let e=cb.makeRenderCommandEncoder(descriptor:desc)!
            e.setRenderPipelineState(pipe);e.setDepthStencilState(ds);e.setCullMode(.none);e.setFrontFacing(.counterClockwise)
            for i in 0..<4 {e.setVertexBuffer(buffers[i],offset:0,index:i)}
            for (i,t) in textures.enumerated(){e.setFragmentTexture(t,index:i)}
            camera.withUnsafeBytes{e.setVertexBytes($0.baseAddress!,length:384,index:4);e.setFragmentBytes($0.baseAddress!,length:384,index:0)}
            live.withUnsafeBytes{e.setVertexBytes($0.baseAddress!,length:320,index:5)}
            balls.withUnsafeBytes{e.setFragmentBytes($0.baseAddress!,length:256,index:1)}
            e.drawIndexedPrimitives(type:.triangle,indexCount:58830,indexType:.uint32,indexBuffer:buffers[4],indexBufferOffset:0)
            e.endEncoding()
        }
        var rows=[[String:Any]](),hashes=[String:String]()
        let orders=mode=="validate" ? ["NM"]:["NN","NM","MN","MN","NM","NN","MN","NM","NM","MN","NN"]
        for (idx,order) in orders.enumerated() {
            for id in order {
                t.external = id=="M" ? draw:nil
                _=try t.batch(4)
                let frames=try t.batch(mode=="validate" ? 1:16)
                let pix=try t.read(),h=sha(pix)
                if let known=hashes[String(id)] {try need(h==known,"drift")}
                else {try pix.write(to:path.appendingPathComponent(pose+String(id)+".rgba"));hashes[String(id)]=h}
                rows.append(["group":idx,"arm":String(id),"hash":h,"gpu":frames.map{$0.gpu},"encode":frames.map{$0.encode},"wall":frames.map{$0.syncWall},"thermal":ProcessInfo.processInfo.thermalState.rawValue])
            }
        }
        try write(["setup":setup,"device":device.name,"rows":rows],pose+"-"+mode+".json")
        t.external=nil
    }
    withExtendedLifetime(hook){}
}
