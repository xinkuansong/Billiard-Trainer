    var codes17=[Int](repeating:0,count:65536)
    for i in 0..<65536 {
        let v=Double(Float16(bitPattern:UInt16(i)))
        if !v.isFinite { codes17[i] = -1; continue }
        let x=min(max(v,0),1)
        let code=x<=0.0031308 ? 12.92*x : 1.055*pow(x,1/2.4)-0.055
        codes17[i]=Int((255*code).rounded(.toNearestOrEven))
    }
    func compare(_ control:Data,_ candidate:Data,_ i:Int,_ k:Int,_ mode:String) throws {
        var n=0,above=0,proxy=0,big=0,peak=Float(0),maxCode=0,invalid=0
        control.withUnsafeBytes {aa in candidate.withUnsafeBytes {bb in
            let a=aa.bindMemory(to:UInt64.self),b=bb.bindMemory(to:UInt64.self)
            for j in a.indices where a[j] != b[j] {
                n+=1
                var local=0,delta=Float(0)
                if (a[j]>>48) != (b[j]>>48) {invalid+=1}
                for channel in 0..<3 {
                    let r=Int((a[j]>>(16*channel))&65535),s=Int((b[j]>>(16*channel))&65535)
                    if r==s {continue}
                    if codes17[r]<0 || codes17[s]<0 {invalid+=1}
                    local=max(local,abs(codes17[r]-codes17[s]))
                    delta=max(delta,abs(Float(Float16(bitPattern:UInt16(r)))-Float(Float16(bitPattern:UInt16(s)))))
                }
                peak=max(peak,delta)
                if delta>0.001 {above+=1}
                if local>0 {proxy+=1}
                if local>1 {big+=1}
                maxCode=max(maxCode,local)
            }
        }}
        try need(invalid==0 && n>0,"no coverage or invalid data")
        rows.append(["view":k,"frame":i,"mode":mode,"changed":n,"gt001":above,"proxy":proxy,"gt1":big,"maxCode":maxCode,"peak":peak])
    }
    for k in 0...1 {
        setView(k)
        let selected=(0..<60).filter{![0,10,20,30,45,59].contains($0)}
        for i in selected {
            try autoreleasepool {
                _=try frame17("W",i,false)
                let reference=try scenes["W"]!.target.read()
                if k==1 && i==1 {
                    _=try frame17("D",i,false)
                    try compare(reference,scenes["D"]!.target.read(),i,k,"stale")
                }
                _=try frame17("D",i,i==1)
                let candidate=try scenes["D"]!.target.read()
                try compare(reference,candidate,i,k,"correct")
                if i==1 {hash17[String(k)]=sha(candidate)}
            }
        }
    }
    setView(0)
    _=try frame17("D",1,true)
    hash17["restored"]=sha(try scenes["D"]!.target.read())
    try write(["rows":rows,"hashes":hash17],route+"-remaining.json")
}
