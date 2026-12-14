    var rows=[[String:Any]](), hash17=[String:String]()
    let poses17=try Data(contentsOf:output.appendingPathComponent("poses.bin")).withUnsafeBytes{Array($0.bindMemory(to:simd_float4x4.self))}
    try need(poses17.count==2 && poses17[0] != poses17[1],"camera")
    func setView(_ idx:Int) {
        SCNTransaction.begin(); SCNTransaction.disableActions=true
        for f in [producer,scenes["W"]!,scenes["D"]!] {f.scene.eye.simdTransform=poses17[idx]}
        SCNTransaction.commit(); SCNTransaction.flush()
    }
    func frame17(_ tag:String,_ i:Int,_ rebuild:Bool) throws -> FrameTime {
        let f=scenes[tag]!
        try place(f,i)
        f.target.base17=(tag=="D" && rebuild) ? producer.target:nil
        try need(f.scene.eye.simdTransform==producer.scene.eye.simdTransform,"camera drift")
        return try f.target.frame()
    }
    let check17=CommandLine.arguments[5]=="check"
    let samples=[0,10,20,30,45,59]
    for k in [0,1,0] {
        setView(k)
        for i in (check17 ? samples:[0,1,2,3]) {
            try autoreleasepool {
                var ref=Data()
                for tag in ["W","D"] {
                    _=try frame17(tag,i,i==0)
                    if !check17 {continue}
                    let data=try scenes[tag]!.target.read()
                    let key=String(k)+tag+"-"+String(i)
                    let h=sha(data)
                    if tag=="W" {ref=data}
                    if let old=hash17[key] {hash17[key+"again"]=h; try need(old==h,"restore "+key); continue}
                    hash17[key]=h
                    if tag=="W" {continue}
                    var edits=[UInt64]()
                    ref.withUnsafeBytes{aa in data.withUnsafeBytes{bb in
                        let a=aa.bindMemory(to:UInt64.self),b=bb.bindMemory(to:UInt64.self)
                        for j in a.indices where a[j] != b[j] {
                            edits.append(UInt64(j)); edits.append(a[j]); edits.append(b[j])
                        }
                    }}
                    try edits.withUnsafeBytes{ try Data($0).write(to:workDir.appendingPathComponent(key+".bin")) }
                }
            }
        }
    }
    if check17 {try write(hash17,route+"-check.json");return}
    for round in 0..<8 {
        for k in [(round/2)%2,1-(round/2)%2] {
            setView(k)
            for tag in (round%2==0 ? ["W","W","D","W"]:["W","D","W","W"]) {
                var gpu=[Double](),cpu=[Double]()
                for i in 0..<60 {
                    try autoreleasepool {
                        let r=try frame17(tag,i,i==0)
                        gpu.append(r.gpu);cpu.append(r.encode)
                    }
                }
                rows.append(["tag":tag,"view":k,"round":round,"gpu":gpu,"cpu":cpu,"thermal":ProcessInfo.processInfo.thermalState.rawValue])
            }
        }
    }
    try write(["rows":rows,"device":device.name,"poses":sha(try Data(contentsOf:output.appendingPathComponent("poses.bin"))),"frames":sha(frames),"size":sheet.allocatedSize],route+".json")
}
