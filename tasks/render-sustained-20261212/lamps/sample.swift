let mode = CommandLine.arguments[5]
let workDir = URL(fileURLWithPath:CommandLine.arguments[6],isDirectory:true)
let poses=[cameraWorld,simd_mul(simd_float4x4(simd_quatf(angle:0.15,axis:SIMD3(0,1,0))),cameraWorld)]
final class Fixture {
    let scene: SceneFixture
    let target: Target
    let nodes: [SCNNode]
    let lights: [SCNLight]
    init(_ route:String) throws {
        let s=try makeScene(package)
        scene=s
        target=try Target(s.renderer,width,height)
        let all=s.scene.rootNode.childNodes.filter{$0.light != nil}
        try need(all.compactMap{$0.light?.type} == [.ambient,.spot,.directional,.area,.area],"lamp order")
        nodes=Array(all[1...2])
        lights=nodes.compactMap{$0.light}
        try need(all.prefix(3).allSatisfy{$0.light?.intensity==0} && all.suffix(2).allSatisfy{($0.light?.intensity ?? 0)>0},"intensity")
        try need(lights.count==2 && lights[0].castsShadow && lights[0].shadowSampleCount==8 && !lights[1].castsShadow,"shadow settings")
        configure(s)
        let base=try variant(route,"base")
        for m in s.mats {
            for (key,texture) in maps where base.contains(key) {
                m.setValue(SCNMaterialProperty(contents:texture),forKey:key)
            }
        }
        install(s,base)
    }
    func set(_ drop:Bool,_ k:Int,_ pose:Int=0) throws {
        SCNTransaction.begin()
        SCNTransaction.disableActions=true
        for i in nodes.indices {nodes[i].light=drop ? nil:lights[i]}
        scene.eye.simdTransform=poses[pose]
        SCNTransaction.commit()
        upload(scene,ballsAt(k),false)
        try need(scene.scene.rootNode.childNodes.filter{$0.light != nil}.count==(drop ? 3:5),"state")
    }
    func draw(_ drop:Bool,_ k:Int,_ pose:Int) throws ->Data {
        try set(drop,k,pose)
        _=try target.batch(4)
        try need(scene.eye.simdTransform==poses[pose],"pose")
        return try target.read()
    }
}
if mode=="trace" {
    var scenes=[(String,Fixture)]()
    for route in ["W30","B3"] {
        for drop in [false,true] {
            let f=try Fixture(route)
            try f.set(drop,0)
            _=try f.target.batch(4)
            scenes.append((route+(drop ? "-detached":"-installed"),f))
        }
    }
    let manager=MTLCaptureManager.shared()
    try need(manager.supportsDestination(.gpuTraceDocument),"trace destination")
    let desc=MTLCaptureDescriptor()
    desc.captureObject=device
    desc.destination = .gpuTraceDocument
    desc.outputURL=workDir.appendingPathComponent("routes.gputrace")
    try manager.startCapture(with:desc)
    do {
        defer { manager.stopCapture() }
        for (name,f) in scenes {
            frameLabel=name
            _=try f.target.frame()
        }
    }
    var hashes=[String:String]()
    for (name,f) in scenes {hashes[name]=sha(try f.target.read())}
    try write(hashes,"capture.json")
} else {
    try need(mode=="compare","mode")
    for route in ["W30","B3"] {
        try autoreleasepool {
            let f=try Fixture(route)
            let target=f.target
            var checks=[[String:Any]](),exact=true
            for (k,pose) in (0...8).map({($0,0)})+[(0,1)] {
                let a=try f.draw(false,k,pose)
                _=try target.frame()
                let aa=try target.read()
                let b=try f.draw(true,k,pose)
                let back=try f.draw(false,k,pose)
                let diff=difference(a,b)
                checks.append(["k":k,"pose":pose,"a":sha(a),"aa":sha(aa),"b":sha(b),"back":sha(back),"diff":diff])
                try write(checks,route+"-checks.json")
                try need(a==aa && a==back,"baseline drift")
                if a != b {
                    try target.save(a,route+"-installed")
                    try target.save(b,route+"-detached")
                    exact=false
                    break
                }
            }
            print(device.name,route,checks.count,exact)
            guard exact else {return}
            for k in [0,8] {
                var rows=[[String:Any]]()
                for j in 0..<9 {
                    let aa=[0,4,8].contains(j),reverse=[2,4,5,7].contains(j)
                    for arm in (reverse ? [1,0]:[0,1]) {
                        try f.set(arm==1 && !aa,k)
                        let warm=try target.batch(4)
                        let times=try target.batch(12)
                        let tail=sha(try target.read())
                        try need(tail==checks[k]["a"] as? String,"timed frame changed")
                        rows.append(["pair":j,"arm":arm,"aa":aa,"warm":warm.map{$0.gpu},"gpu":times.map{$0.gpu},
                            "wall":times.map{$0.syncWall},"tail":tail,"thermal":ProcessInfo.processInfo.thermalState.rawValue])
                    }
                }
                try write(rows,route+"-"+String(k)+".json")
            }
        }
    }
}
