struct State {
    let camera:simd_float4x4, values:[V]
    init(_ key:String,_ i:Int) {
        var c=cameraWorld
        var v=ballsAt(key=="spread" ? 8 : (key=="empty" ? 7:0))
        switch key {
        case "yaw":
            let q=simd_quatf(angle:Float(i+1)*0.025,axis:SIMD3<Float>(0,1,0))
            c=simd_mul(simd_float4x4(q),cameraWorld)
        case "roll":v[0].x+=Float(i+1)*0.018
        case "spread":v[5].x+=Float(i+1)*0.014
        case "fade":v[7].w=0.85*Float(11-i)/12
        case "edge","high":
            let eye=SCNNode()
            eye.simdPosition=key=="edge" ? SIMD3(-1.72,0.909,-0.31):SIMD3(-0.01,4.3,0)
            eye.simdLook(at:SIMD3(0,0.8,0))
            c=eye.simdTransform
        case "empty":break
        default:preconditionFailure()
        }
        camera=c;values=v
    }
    var digest:String {
        var c=camera
        return sha(withUnsafeBytes(of:&c){Data($0)}+payload(values,false))
    }
}
func show(_ f:Fixture,_ balls:[SCNNode],_ x:State,_ hide:Bool=false) {
    SCNTransaction.begin();SCNTransaction.disableActions=true
    f.scene.eye.simdTransform=x.camera
    for (i,b) in balls.enumerated() {
        let v=x.values[i]
        b.simdPosition=SIMD3(v.x,0.8+v.z,v.y)
        b.opacity=CGFloat(v.w/0.85)
        b.isHidden=hide || v.w<=0
    }
    SCNTransaction.commit()
    upload(f.scene,x.values,false)
}
func residual(_ a:Data,_ b:Data)->[UInt32] {
    precondition(a.count==width*height*4 && a.count==b.count)
    return a.withUnsafeBytes { (p:UnsafeRawBufferPointer) -> [UInt32] in
        b.withUnsafeBytes { (q:UnsafeRawBufferPointer) -> [UInt32] in
            let x=p.bindMemory(to:UInt32.self),y=q.bindMemory(to:UInt32.self)
            var changes=[UInt32]()
            for j in 0..<x.count where x[j] != y[j] {
                changes.append(UInt32(j));changes.append(x[j]);changes.append(y[j])
            }
            return changes
        }
    }
}
func gather(_ route:String,_ f:Fixture,_ balls:[SCNNode],_ key:String,_ seq:[State]) throws {
    let target=f.target
    let prefix=route+"-"+key
    var hashes=[[String]](),reference=[Data](),other=[Data]()
    for arm in [0,1,2] {
        try f.set(arm==1,0)
        show(f,balls,seq[0])
        _=try target.batch(4)
        var ids=[String]()
        for (i,x) in seq.enumerated() {
            let raw:Data=try autoreleasepool {
                show(f,balls,x)
                _=try target.frame()
                try need(f.scene.eye.simdTransform==x.camera,"camera")
                return try target.read()
            }
            ids.append(sha(raw))
            if arm==0 {reference.append(raw)}
            if arm==1 {other.append(raw)}
            if arm==2 && raw != reference[i] {
                try target.save(reference[i],prefix+"-drift-first")
                try target.save(raw,prefix+"-drift-back")
                try fail("original drift "+prefix+" at "+String(i))
            }
        }
        hashes.append(ids)
    }
    var rows=[[String:Any]](),peak = -1,largest = -1,selected=0
    for i in seq.indices {
        let d=residual(reference[i],other[i])
        let diff=difference(reference[i],other[i])
        try need(diff["changedPixels"]==d.count/3,"raw delta")
        let mx=diff["maximumChannelDifference"]!
        if mx>peak || (mx==peak && d.count>largest) {selected=i;peak=mx;largest=d.count}
        let data=d.withUnsafeBytes{Data($0)}
        try data.write(to:output.appendingPathComponent(prefix+"-"+String(i)+".delta"))
        rows.append(["i":i,"input":seq[i].digest,"a":hashes[0][i],"b":hashes[1][i],"back":hashes[2][i],
                     "diff":diff,"bytes":data.count,"delta":sha(data),"visible":seq[i].values.filter{$0.w>0}.count])
    }
    var visibility=0
    if key != "empty" {
        show(f,balls,seq[selected],true)
        _=try target.batch(3)
        let blank=try target.read()
        visibility=residual(reference[selected],blank).count/3
        try need(visibility>0,"ball visibility "+prefix)
        if key=="edge" {try target.save(blank,prefix+"-hidden")}
    }
    try target.save(reference[selected],prefix+"-a")
    try target.save(other[selected],prefix+"-b")
    try write(["frames":rows,"selected":selected,"ballPixels":visibility,"gpu":device.name],prefix+".json")
    print(prefix,seq.count,"peak",peak,"points at peak",largest/3,"ball pixels",visibility)
    fflush(stdout)
}
func bench(_ route:String,_ f:Fixture,_ balls:[SCNNode],_ key:String,_ seq:[State]) throws {
    let prefix=route+"-"+key
    let path=output.appendingPathComponent(prefix+".json")
    let meta=try JSONSerialization.jsonObject(with:Data(contentsOf:path)) as! [String:Any]
    let checks=meta["frames"] as! [[String:Any]]
    var rows=[[String:Any]]()
    let t=f.target
    for j in 0..<9 {
        let aa=[0,4,8].contains(j),reverse=[2,4,5,7].contains(j)
        for arm in (reverse ? [1,0]:[0,1]) {
            let drop=arm==1 && !aa
            let id=drop ? "b":"a"
            try f.set(drop,0)
            show(f,balls,seq[0])
            let warm=try t.batch(4)
            let first=sha(try t.read())
            try need(first==(checks[0][id] as? String),"warm state "+prefix)
            var gpu=[Double](),wall=[Double](),enc=[Double]()
            for (i,x) in seq.enumerated() {
                try autoreleasepool {
                    let start=CACurrentMediaTime()
                    show(f,balls,x)
                    let prep=(CACurrentMediaTime()-start)*1000
                    let r=try t.frame()
                    gpu.append(r.gpu);wall.append(r.syncWall+prep);enc.append(r.encode+prep)
                    try need(f.scene.eye.simdTransform==x.camera && x.digest==(checks[i]["input"] as? String),"input drift")
                }
            }
            let tail=sha(try t.read())
            try need(tail==(checks.last![id] as? String),"end state "+prefix)
            rows.append(["pair":j,"arm":arm,"aa":aa,"gpu":gpu,"wall":wall,"encode":enc,
                         "warm":warm.map{$0.gpu},"first":first,"tail":tail,"thermal":ProcessInfo.processInfo.thermalState.rawValue])
        }
        try write(rows,prefix+"-time.json")
    }
    print("Timed",prefix,rows.count)
    fflush(stdout)
}
try need(mode=="motion","wrong mode")
for route in ["W30","B3"] {
    try autoreleasepool {
        let f=try Fixture(route)
        let nodes=try (0..<16).map{try unwrap(f.scene.scene.rootNode.childNode(withName:"motionBall"+String($0),recursively:false),"ball")}
        let continuous=["yaw","roll","spread","fade"]
        let sequences=continuous.map{key in (key,(0..<12).map{State(key,$0)})}+["edge","high","empty"].map{($0,[State($0,0)])}
        for (key,seq) in sequences {try autoreleasepool {try gather(route,f,nodes,key,seq)}}
        for (key,seq) in sequences.prefix(3) {try autoreleasepool {try bench(route,f,nodes,key,seq)}}
    }
}
