func experiment() throws {
    let route=CommandLine.arguments[7]
    let other=route=="B3" ? "R":"U"
    let names=["W","G","K",other]
    var scenes=[String:Fixture]()
    for name in names {
        let f=try Fixture(route)
        let shader=try variant(route,name)
        install(f.scene,shader)
        if name=="R" {
            let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm_srgb,width:128,height:64,mipmapped:false)
            desc.usage = .shaderRead
            desc.storageMode = .shared
            let tex=device.makeTexture(descriptor:desc)!
            let bytes=try Data(contentsOf:output.appendingPathComponent("joint14.bin"))
            bytes.withUnsafeBytes{tex.replace(region:MTLRegionMake2D(0,0,128,64),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:512)}
            f.scene.mats[0].setValue(SCNMaterialProperty(contents:tex),forKey:"bakedRailAO")
        }
        try need(f.scene.mats.count==1,"shared material")
        scenes[name]=f
    }
    try need(Set(scenes.values.map{ObjectIdentifier($0.scene.mats[0])}).count==names.count,"shared scenes")
    let frames=try Data(contentsOf:output.appendingPathComponent("slots.bin"))
    let states=frames.withUnsafeBytes {Array($0.bindMemory(to:V.self))}
    let eye=State("edge",0).camera
    func place(_ f:Fixture,_ i:Int) throws {
        let vals=Array(states[i*16..<(i+1)*16])
        let q=simd_quatf(angle:(Float(i%12)-5.5)*0.033,axis:SIMD3<Float>(0,1,0))
        SCNTransaction.begin(); SCNTransaction.disableActions=true
        f.scene.eye.simdTransform=simd_mul(simd_float4x4(q),eye)
        let order=[10,11,12,13,14,15,1,2,3,4,5,6,7,8,9,0]
        for (j,v) in vals.enumerated() {
            let b=f.scene.scene.rootNode.childNode(withName:"motionBall"+String(order[j]),recursively:false)!
            b.isHidden=v.w<=0
            b.opacity=CGFloat(v.w/0.85)
            b.simdPosition=SIMD3(v.x,0.8+v.z,v.y)
        }
        upload(f.scene,vals,false)
        SCNTransaction.commit()
        SCNTransaction.flush()
    }
    var hashes=[String:String]()
    for name in names {
        let f=scenes[name]!
        try place(f,0)
        _=try f.target.batch(8)
    }
    for i in 0..<24 {
        try autoreleasepool {
            var original=Data()
            for name in names {
                let f=scenes[name]!
                try place(f,i)
                _=try f.target.batch(2)
                let data=try f.target.read()
                let key=name+String(i)
                hashes[key]=sha(data)
                if name=="W" {
                    original=data
                    try need(data.count==width*height*8,"shape")
                    let lit=data.withUnsafeBytes { p in p.bindMemory(to:UInt16.self).enumerated().contains{$0.offset%4==0 && $0.element>0x3000} }
                    try need(lit,"empty frame")
                }else{
                    var edits=[UInt64]()
                    original.withUnsafeBytes{aa in data.withUnsafeBytes{bb in
                        let a=aa.bindMemory(to:UInt64.self), b=bb.bindMemory(to:UInt64.self)
                        for j in a.indices where a[j] != b[j] {
                            edits.append(UInt64(j)); edits.append(a[j]); edits.append(b[j])
                        }
                    }}
                    try need(edits.count < 3*900000,"excessive changes")
                    try edits.withUnsafeBytes{try Data($0).write(to:workDir.appendingPathComponent(key+".bin"))}
                }
            }
        }
    }
    var rows=[[String:Any]]()
    let orders=["GKX","GXK","KGX","KXG","XGK","XKG"]
    for round in 0..<12 {
        let order=orders[round/2].map{String($0)=="X" ? other:String($0)}
        var labels=["W","W",order[0],"W",order[1],"W",order[2],"W"]
        if round%2==1 {labels.reverse()}
        for halfIndex in (round%2==0 ? [0,1]:[1,0]) {
            for label in labels {
                let f=scenes[label]!
                var gpu=[Double](), cpu=[Double]()
                for j in 0..<24 {
                    try autoreleasepool{
                        try place(f,halfIndex*12+j%12)
                        let r=try f.target.frame()
                        if j>=12 {gpu.append(r.gpu);cpu.append(r.encode)}
                    }
                }
                rows.append(["tag":label,"round":round,"segment":halfIndex,"gpu":gpu,"cpu":cpu,
                             "thermal":ProcessInfo.processInfo.thermalState.rawValue])
            }
        }
    }
    for name in names {
        let f=scenes[name]!
        try place(f,0)
        _=try f.target.batch(2)
        hashes[name+"restore"]=sha(try f.target.read())
    }
    try write(["device":device.name,"rows":rows,"hashes":hashes,"stream":sha(frames)],route+".json")
}
