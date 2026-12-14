        var rows=[[String:Any]](),hashes=[String:String]()
        let variants=order[0].reduce([String]()){ $0.contains($1) ? $0 : $0+[$1] }
        let validate=mode=="validate"
        // Check each output outside timed blocks. Preserve sample-classification images only in work.
        for key in variants+["zones"] {
            current=key
            t.external=draw
            _=try t.batch(2)
            if key=="discard" { continue }
            let pix=try t.read()
            hashes[key]=sha(pix)
            if ["zones","scalar","f15"].contains(key) {
                try pix.write(to:path.appendingPathComponent(pose+"-"+key+".rgba"))
            }
        }
        let inputHash=sha(balls)
        if !validate {
            for (round,sequence) in order.enumerated() {
                for (idx,key) in sequence.enumerated(){
                    current=key
                    _=try t.batch(3)
                    let frames=try t.batch(10)
                    if key=="f15" && idx==sequence.count-1 {
                        let check=sha(try t.read());try need(check==hashes[key]!,"full output drift")
                    }
                    rows.append(["round":round,"index":idx,"arm":key,"gpu":frames.map{$0.gpu},"encode":frames.map{$0.encode},"wall":frames.map{$0.syncWall},"thermal":ProcessInfo.processInfo.thermalState.rawValue])
                }
                print(pose,round,CACurrentMediaTime()-start)
                fflush(stdout)
            }
        }
        try write(["device":device.name,"rows":rows,"images":hashes,"balls":inputHash,"active":ballsAt(pose=="rack" ? 8:0).filter{$0.w>0}.count],pose+"-"+mode+".json")
        t.external=nil
    }
    withExtendedLifetime(hook){}
}
