let poses = [cameraWorld,simd_mul(simd_float4x4(simd_quatf(angle:0.15,axis:SIMD3(0,1,0))),cameraWorld)]
for route in ["W30","B3"] {
    try autoreleasepool {
        let scene=try makeScene(package)
        let target=try Target(scene.renderer,width,height)
        let base=try variant(route,"base"), test=try variant(route,"guarded")
        let marker=try variant(route,"marker")
        configure(scene)
        for m in scene.mats {
            for (key,texture) in maps where base.contains(key) {
                m.setValue(SCNMaterialProperty(contents:texture),forKey:key)
            }
        }
        func draw(_ source:String,_ k:Int,_ pose:Int=0) throws -> Data {
            scene.eye.simdTransform=poses[pose]
            install(scene,source)
            upload(scene,ballsAt(k),source != base)
            _=try target.batch(3)
            try need(scene.eye.simdTransform==poses[pose],"camera changed")
            return try target.read()
        }
        let a0=try draw(base,0)
        try target.save(a0,route+"-original")
        let m0=try draw(marker,0)
        let hit=difference(a0,m0)
        let blank=try draw(base,7)
        let unmarked=try draw(marker,7)
        try need(hit["changedPixels"]!>10000 && counts(a0)["magenta"]==0 && blank==unmarked && blank != a0,"marker failed")
        var checks=[[String:Any]]()
        var exact=true
        for (k,pose) in (0...12).map({($0,0)})+[(0,1)] {
            let a=try draw(base,k,pose)
            _=try target.frame()
            let aa=try target.read()
            let b=try draw(test,k,pose)
            let restored=try draw(base,k,pose)
            try need(a==aa && a==restored,"baseline drift")
            if k==0 {try need((a==a0)==(pose==0),"pose mismatch")}
            let diff=difference(a,b)
            if a != b {
                if exact {
                    try target.save(a,route+"-first-failure-a")
                    try target.save(b,route+"-first-failure-b")
                }
                exact=false
            }
            checks.append(["k":k,"pose":pose,"a":sha(a),"aa":sha(aa),"b":sha(b),"restored":sha(restored),"delta":diff])
        }
        let inputs=(0...12).map {sha(payload(ballsAt($0),false))}
        let summary:[String:Any]=["checks":checks,"exact":exact,"inputs":inputs,"marker":hit,
            "gpu":device.name,"width":width,"height":height,"samples":target.msaa.sampleCount]
        try write(summary,route+"-checks.json")
        print(route,"exact",exact,hit)
        guard exact else {return}
        scene.eye.simdTransform=cameraWorld
        for spread in [false,true] {
            let workload=spread ? "spread":"five"
            let states=(0..<6).map { i -> [V] in
                var b=ballsAt(spread ? 8:i)
                if spread {b[5].x += Float(i)*0.036}
                return b
            }
            for (i,b) in states.enumerated() {
                func checkFrame(_ v:Bool) throws -> Data {
                    install(scene,v ? test:base)
                    upload(scene,b,v)
                    _=try target.batch(3)
                    return try target.read()
                }
                let a=try checkFrame(false), b1=try checkFrame(true), aa=try checkFrame(false)
                try need(a==b1 && a==aa,"timing fixture differs at \(i)")
            }
            var rows=[[String:Any]]()
            for j in 0..<9 {
                let noise=[0,4,8].contains(j)
                let reverse=[2,4,5,7].contains(j)
                var tails=Set<String>()
                for arm in (reverse ? [1,0]:[0,1]) {
                    let guarded=arm==1 && !noise
                    install(scene,guarded ? test:base)
                    upload(scene,states[0],guarded)
                    let warm=try target.batch(4)
                    var gpu=[Double](),wall=[Double](),cpu=[Double]()
                    for i in 0..<12 {
                        let b=states[i%6]
                        let start=CACurrentMediaTime()
                        upload(scene,b,guarded)
                        let prep=CACurrentMediaTime()-start
                        let frame=try target.frame()
                        wall.append(frame.syncWall+prep*1000)
                        cpu.append(frame.encode+prep*1000)
                        gpu.append(frame.gpu)
                    }
                    let tail=sha(try target.read())
                    tails.insert(tail)
                    try need(scene.eye.simdTransform==cameraWorld,"pose drift")
                    rows.append(["pair":j,"arm":arm,"noise":noise,"warm":warm.map{$0.gpu},"ms":gpu,"wall":wall,"cpu":cpu,
                                 "tail":tail,"thermal":ProcessInfo.processInfo.thermalState.rawValue])
                }
                try need(tails.count==1,"tail mismatch")
                try write(rows,route+"-"+workload+".json")
            }
        }
    }
}
