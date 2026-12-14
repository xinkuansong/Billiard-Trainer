func experiment() throws {
    let f=try Fixture("W30")
    let transient=try Target(f.scene.renderer,width,height,transient:true)
    let nodes=try (0..<16).map{try unwrap(f.scene.scene.rootNode.childNode(withName:"motionBall"+String($0),recursively:false),"ball")}
    let layout:[String:Any]=["device":device.name,"orig":maps["clothResponse"]!.allocatedSize,
        "fold":maps["clothFold"]!.allocatedSize,"plane":maps["clothPlane"]!.allocatedSize,
        "private":f.target.bytes,"transient":transient.bytes]
    try write(layout,"layout-"+mode+".json")
    func selectArm(_ k:String)->Target {
        install(f.scene,f.sources[["X","F"].contains(k) ? 1:0])
        return ["M","X"].contains(k) ? transient:f.target
    }
    let seqs=["yaw","roll","spread","fade","edge","high","empty"]
    for key in seqs {
        let all=(0..<(seqs.prefix(4).contains(key) ? 12:1)).map{State(key,$0)}
        let seq=mode=="validate" ? [all[0]]:all
        let ref=try Data(contentsOf:output.appendingPathComponent("W30-"+key+".json"))
        let checks=(try JSONSerialization.jsonObject(with:ref) as! [String:Any])["frames"] as! [[String:Any]]
        var refs=[String:[String]]()
        var audit=[[String:Any]]()
        try autoreleasepool {
            var orig=[Data](),folded=[Data]()
            for k in ["J","F","X","M","J"] {
                let t=selectArm(k)
                show(f,nodes,seq[0])
                _=try t.batch(3)
                var hashes=[String]()
                for (i,x) in seq.enumerated() {
                    try autoreleasepool {
                        show(f,nodes,x)
                        _=try t.frame()
                        let raw=try t.read(),h=sha(raw)
                        hashes.append(h)
                        try need(x.digest==checks[i]["input"] as? String && f.scene.eye.simdTransform==x.camera,"input")
                        if k=="J" || k=="M" {
                            try need(h==checks[i]["b"] as? String,"archived J mismatch "+k+" "+key+" "+String(i))
                            if orig.count<=i {orig.append(raw)}
                        } else if k=="X" {
                            try need(raw==folded[i],"transient mismatch "+key)
                        } else {
                            folded.append(raw)
                            let points=residual(orig[i],raw)
                            let bytes=points.withUnsafeBytes{Data($0)}
                            let info=difference(orig[i],raw)
                            try bytes.write(to:output.appendingPathComponent(key+"-"+String(i)+".delta"))
                            audit.append(["frame":i,"input":x.digest,"J":sha(orig[i]),"F":h,"delta":sha(bytes),"diff":info])
                            try need(info["maximumChannelDifference"]!<=3 && points.count/3<width*height/20,"F review")
                        }
                    }
                }
                refs[k]=hashes
            }
        }
        try write(["frames":audit,"hashes":refs],key+"-"+mode+".json")
        print(mode,key,"frames",seq.count)
        fflush(stdout)
        if mode=="validate" {break}
        if !seqs.prefix(3).contains(key) {continue}
        var rows=[[String:Any]]()
        for k in ["J","F","M","X"] {
            let t=selectArm(k)
            for x in seq {show(f,nodes,x);_=try t.frame()}
        }
        let orders=["JJ","JFXM","FMJX","MXFJ","XJMF","JJ","XJMF","MXFJ","FMJX","JFXM","JJ"]
        for (idx,order) in orders.enumerated() {
            for ch in order {
                let k=String(ch)
                let t=selectArm(k)
                show(f,nodes,seq[0])
                _=try t.batch(4)
                let first=sha(try t.read())
                var gpu=[Double](),wall=[Double](),enc=[Double]()
                for x in seq {
                    try autoreleasepool {
                        let start=CACurrentMediaTime()
                        show(f,nodes,x)
                        let prep=(CACurrentMediaTime()-start)*1000
                        let r=try t.frame()
                        gpu.append(r.gpu);wall.append(r.syncWall+prep);enc.append(r.encode+prep)
                        try need(f.scene.eye.simdTransform==x.camera,"camera drift")
                    }
                }
                let tail=sha(try t.read())
                try need(first==refs[k]!.first && tail==refs[k]!.last,"timed endpoints")
                rows.append(["group":idx,"arm":k,"gpu":gpu,"wall":wall,"encode":enc,"first":first,"tail":tail,
                             "thermal":ProcessInfo.processInfo.thermalState.rawValue])
            }
            try write(rows,key+"-timing.json")
        }
    }
}
do {try experiment()} catch {print("Experiment failed",error.localizedDescription);exit(1)}
