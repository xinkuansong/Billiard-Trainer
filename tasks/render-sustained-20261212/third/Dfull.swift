func experiment() throws {
    axisIndex.enabled=false
    func make(_ key:String)throws -> (Fixture,[SCNNode],Target) {
        arm=key
        let f=try Fixture("W30"),s=f.scene
        let balls=try (0..<16).map{try unwrap(s.scene.rootNode.childNode(withName:"motionBall"+String($0),recursively:false),"ball")}
        install(s,f.sources[0])
        if mode=="control" {
            let m=s.mats[0]
            m.shaderModifiers=m.shaderModifiers?.filter{$0.key == .geometry}
            m.metalness.contents=Float(0)
            m.diffuse.contents=NSColor(white:0.35,alpha:1)
        }
        return (f,balls,try Target(s.renderer,width,height,transient:true))
    }
    if mode=="control" {
        let (f,balls,t)=try make(ProcessInfo.processInfo.environment["CONTROL"]!)
        for key in ["yaw","edge"] {
            show(f,balls,State(key,0))
            _=try t.batch(4)
            try t.read().write(to:URL(fileURLWithPath:CommandLine.arguments[6]).appendingPathComponent(arm+key))
        }
        return
    }
    let arms=["W","S","X"]
    let scenes=try Dictionary(uniqueKeysWithValues:arms.map{($0,try make($0))})
    var rows=[[String:Any]]()
    for key in ["yaw","roll","moving","rail","fade"] {
        let seq=(0..<(mode=="validate" ? 1:12)).map{State(key,$0)}
        var hashes=[String:[String]]()
        var originals=[Data]()
        var diff=[[String:Any]]()
        for id in arms+["W"] {
            let (f,balls,t)=scenes[id]!
            show(f,balls,seq[0])
            _=try t.batch(3)
            var digest=[String]()
            for (j,x) in seq.enumerated(){
                show(f,balls,x)
                _=try t.frame()
                let raw=try t.read()
                digest.append(sha(raw))
                if id=="W" {
                    if originals.count<=j {originals.append(raw)} else {try need(raw==originals[j],"unstable")}
                } else {
                    diff.append(["arm":id,"frame":j,"diff":difference(raw,originals[j]),"state":x.digest])
                }
            }
            hashes[id]=digest
        }
        try write(["hashes":hashes,"diff":diff],key+"-"+mode+".json")
        if mode=="validate" {break}
        if key=="fade" {continue}
        for (index,order) in ["WW","WSX","SXW","XWS","WW","SWX","WXS","XSW","WW"].enumerated() {
            for step in order {
                let id=String(step)
                let (f,balls,t)=scenes[id]!
                show(f,balls,seq[0]);_=try t.batch(4)
                let first=sha(try t.read())
                var gpu=[Double](),wall=[Double](),encode=[Double]()
                for x in seq {
                    let start=CACurrentMediaTime()
                    show(f,balls,x)
                    let prep=(CACurrentMediaTime()-start)*1000
                    let r=try t.frame()
                    gpu.append(r.gpu);wall.append(r.syncWall+prep);encode.append(r.encode+prep)
                    try need(f.scene.eye.simdTransform==x.camera,"camera")
                }
                let last=sha(try t.read())
                try need(first==hashes[id]!.first && last==hashes[id]!.last,"endpoints")
                rows.append(["arm":id,"group":index,"key":key,"gpu":gpu,"wall":wall,"encode":encode,"first":first,"last":last,"thermal":ProcessInfo.processInfo.thermalState.rawValue])
            }
        }
        try write(rows,"timing.json")
    }
}
