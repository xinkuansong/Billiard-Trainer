func experiment() throws {
    let path=URL(fileURLWithPath:CommandLine.arguments[6])
    let f0=try Fixture("W30"), f1=try Fixture("W30")
    axisIndex.enabled=false
    for f in [f0,f1] {
        try need(f.scene.mats.count==1,"one shared cloth")
        install(f.scene,f.sources[0])
    }
    let m=f1.scene.mats[0]
    precondition(m !== f0.scene.mats[0])
    // INSERT_BINDING
    precondition(f0.scene.mats[0].normal.contents != nil && m.emission.contents is MTLTexture)
    let frames=try Data(contentsOf:path.appendingPathComponent("stream14"))
    let states=frames.withUnsafeBytes {Array($0.bindMemory(to:V.self))}
    let eye=State("edge",0).camera
    func place(_ f:Fixture,_ i:Int) throws {
        let vals=Array(states[i*16..<(i+1)*16])
        let q=simd_quatf(angle:(Float(i%12)-5.5)*0.033,axis:SIMD3<Float>(0,1,0))
        SCNTransaction.begin(); SCNTransaction.disableActions=true
        f.scene.eye.simdTransform=simd_mul(simd_float4x4(q),eye)
        for (j,v) in vals.enumerated() {
            let b=f.scene.scene.rootNode.childNode(withName:"motionBall"+String(j),recursively:false)!
            b.isHidden=v.w<=0
            b.opacity=CGFloat(v.w/0.85)
            b.simdPosition=SIMD3(v.x,0.8+v.z,v.y)
        }
        upload(f.scene,vals,false)
        SCNTransaction.commit()
        SCNTransaction.flush()
    }
    var hashes=[String:String]()
    for (tag,f) in [("W",f0),("P",f1)] {
        try place(f,0)
        _=try f.target.batch(8)
        for i in 0..<24 {
            try place(f,i)
            _=try f.target.batch(2)
            let bytes=try f.target.read()
            hashes[tag+String(i)]=sha(bytes)
            try bytes.write(to:path.appendingPathComponent(tag+String(i)+".half"))
        }
    }
    var rows=[[String:Any]]()
    for round in 0..<12 {
        let labels=round%2==0 ? ["W","W","P","W"]:["W","P","W","W"]
        for halfIndex in (round%2==0 ? [0,1]:[1,0]) {
            for label in labels {
                let f=label=="W" ? f0:f1
                var gpu=[Double](),cpu=[Double]()
                for j in 0..<24 {
                    try place(f,halfIndex*12+j%12)
                    let r=try f.target.frame()
                    if j>=12 {gpu.append(r.gpu);cpu.append(r.encode)}
                }
                rows.append(["tag":label,"round":round,"segment":halfIndex,"gpu":gpu,"cpu":cpu,
                             "thermal":ProcessInfo.processInfo.thermalState.rawValue])
            }
        }
    }
    for (tag,f) in [("W",f0),("P",f1)] {
        try place(f,0)
        _=try f.target.batch(2)
        hashes[tag+"restore"]=sha(try f.target.read())
    }
    try write(["device":device.name,"rows":rows,"hashes":hashes,"stream":sha(frames)],"table14.json")
}
