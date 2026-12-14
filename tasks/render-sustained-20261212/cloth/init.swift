    let eye17=State("edge",0).camera
    let producer=try Fixture(route)
    let mat17=producer.scene.mats[0]
    producer.scene.eye.simdTransform=eye17
    producer.scene.camera.wantsHDR=false
    for b in producer.scene.scene.rootNode.childNodes where b.name?.hasPrefix("motionBall")==true {b.isHidden=true}
    install(producer.scene,try variant(route,"pre"))
    var mods17=mat17.shaderModifiers!
    mods17[.fragment]="#pragma body\n_output.color=float4(_surface.emission.rgb,(_surface.emission.r < -10.f ? 1.f:.625f));"
    mat17.shaderModifiers=mods17
    upload(producer.scene,Array(repeating:V.zero,count:16),false)
    SCNTransaction.flush()
    let setup17=try producer.target.batch(CommandLine.arguments[5]=="check" ? 3:25)
    let pixels17=try producer.target.read()
    let sheet=producer.target.color
    let hits17=pixels17.withUnsafeBytes { buf in buf.bindMemory(to: SIMD4<Float16>.self).reduce(0) { n, v in
        n + (v.w==0.625 && v.x > -4.9 && v.y>0 && v.z>0 ? 1:0)
    }}
    let centre17=pixels17.withUnsafeBytes {$0.bindMemory(to:SIMD4<Float16>.self)[width*height/2+width/2]}
    try write(["hits":hits17,"size":sheet.allocatedSize,"sha":sha(pixels17),"center":String(describing:centre17),"gpu":setup17.map{$0.gpu},"cpu":setup17.map{$0.encode},"wall":setup17.map{$0.fullWall}],route+CommandLine.arguments[5]+"-base.json")
    try need(hits17>100000,"missing producer")
