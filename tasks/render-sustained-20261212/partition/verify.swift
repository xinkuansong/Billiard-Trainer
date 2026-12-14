        for k in 0...1 {
            setView(k)
            for i in 0..<60 {
                try autoreleasepool {
                    _=try frame17("W",i,false)
                    let ref=try scenes["W"]!.target.read()
                    if k==1 && i==0 {
                        _=try frame17("D",i,false)
                        try compare(ref,scenes["D"]!.target.read(),i,k,"stale")
                    }
                    _=try frame17("D",i,i==0)
                    let next=try scenes["D"]!.target.read()
                    if i==0 {
                        try producer.scan(k)
                        hash17[String(k)]=sha(next)
                        hash17["W"+String(k)]=sha(ref)
                    }
                    try compare(ref,next,i,k,"correct")
                }
            }
        }
        setView(0)
        _=try frame17("D",0,true)
        hash17["restored"]=sha(try scenes["D"]!.target.read())
        try write(["rows":rows,"hashes":hash17],route+"-remaining.json")
        return
    }
    for k in [0,1,0] {
        setView(k)
        for i in 0..<4 {
            for tag in ["W","D"] {_=try frame17(tag,i,i==0)}
        }
    }
