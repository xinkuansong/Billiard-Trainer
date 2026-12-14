        func runArm(_ tag:String,_ count:Int) throws ->[[Double]] {
            try check()
            guard UIApplication.shared.applicationState == .active else {throw problem("inactive")}
            select(tag)
            var times=[[Double]]()
            for _ in 0..<count {times.append(try autoreleasepool{try draw()})}
            try check()
            return times
        }
        var stored=Set<String>()
        func image(_ arm:String,_ key:String) throws {
            _=try runArm(arm,3)
            let bytes=try pixels()
            let hash=SHA256.hash(data:bytes).map{String(format:"%02x",$0)}.joined()
            if stored.insert(hash).inserted {
                let data=try (bytes as NSData).compressed(using:.zlib)
                try data.write(to:folder.appendingPathComponent(label+"-"+hash+".deflate"),options:.atomic)
            }
            checks.append(["key":key,"arm":arm,"sha":hash])
        }
        try image("A","initial")
        for code in codes {_=try runArm(code,3)}
        _=try runArm("A",48)
        for round in 0..<8 {
            for j in 0..<codes.count {
                let i=(round*3+(round%2==0 ? j:codes.count-1-j))%codes.count
                let tag=codes[i]
                let order=(round+i)%2==0 ? ["A",tag,tag,"A"]:[tag,"A","A",tag]
                for (k,ch) in order.enumerated() {
                    let time=try runArm(ch,4)
                    samples.append(["round":round,"block":j,"side":k,"tag":tag,"arm":ch,"time":time,"thermal":thermal])
                }
            }
        }
        save(label+"-progress",["samples":samples])
        try image("A","restored")
        for code in codes {try autoreleasepool{try image(code,"coverage")}}
        try image("Z","branch")
        try image("A","final")
        save(label,["samples":samples,"images":checks,"slots":(material.value(forKey:"contactUniforms") as? NSData)==slots])
