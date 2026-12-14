func experiment() throws {
    let f=try Fixture("W30"), s=f.scene
    let kind=ProcessInfo.processInfo.environment["MATERIAL"]!
    s.camera.wantsHDR=false
    s.scene.background.contents=NSColor.black
    let t=try Target(s.renderer,width,height,transient:true)
    axisIndex.enabled=false
    install(s,f.sources[0])
    upload(s,capturedBalls,false)
    let m=s.mats[0]
    if kind=="pbr" {
        m.shaderModifiers=m.shaderModifiers?.filter{$0.key == .geometry}
        m.metalness.contents=Float(0)
        m.diffuse.contents=NSColor(white:0.35,alpha:1)
    } else if kind=="emission" {
        var mods=m.shaderModifiers!
        mods[.fragment]="#pragma body\n_output.color=float4(_surface.emission.rgb,1.0);"
        m.shaderModifiers=mods
    }
    let path=URL(fileURLWithPath:CommandLine.arguments[6])
    for pose in ["base","low"] {
        s.eye.simdTransform=pose=="base" ? cameraWorld:State("edge",0).camera
        SCNTransaction.flush()
        _=try t.batch(3)
        let bytes=try t.read()
        try need(bytes.count==width*height*8,"rgba16f")
        try bytes.write(to:path.appendingPathComponent(kind+"-"+lightCase+"-"+pose+".rgba"))
    }
}
