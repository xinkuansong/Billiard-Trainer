func experiment() throws {
    let f=try Fixture("W30"),s=f.scene
    s.camera.wantsHDR=false
    s.scene.background.contents=NSColor.black
    let t=try Target(s.renderer,width,height,transient:true)
    var count=0
    s.table.enumerateHierarchy{ n,_ in
        guard let g=n.geometry else {return}
        guard let i=g.materials.firstIndex(where:{$0.name=="TaiNi"}) else {n.geometry=nil;return}
        let sub=SCNGeometry(sources:g.sources,elements:[g.elements[i]],sourceChannels:g.geometrySourceChannels)
        sub.materials=[g.materials[i]]
        n.geometry=sub;count+=1
    }
    try need(count==1,"mesh")
    axisIndex.enabled=false
    install(s,f.sources[0])
    upload(s,capturedBalls,false)
    s.eye.simdTransform=cameraWorld
    let m=s.mats[0]
    for (name,expr) in [("coverage","float3(1)"),("rough","float3(_surface.roughness)"),
         ("normal","0.5+0.5*normalize((scn_frame.inverseViewTransform*float4(_surface.normal,0)).xyz)"),
         ("linear","_surface.emission.rgb"),("native","_output.color.rgb")] {
        var mods=m.shaderModifiers!
        mods[.fragment]="#pragma body\n_output.color=float4("+expr+",1.0);"
        m.shaderModifiers=mods
        SCNTransaction.flush()
        _=try t.batch(3)
        let bytes=try t.read()
        try need(bytes.count==width*height*8,"rgba16f")
        try bytes.write(to:URL(fileURLWithPath:CommandLine.arguments[6]).appendingPathComponent(name+"-ref.rgba"))
    }
}
