func isolate(_ f:Fixture, _ route:String) throws -> (Int)->Void {
    let table=f.scene.table
    let body=try unwrap(table.childNode(withName:"Plane_001",recursively:true),"main mesh")
    let leg=try unwrap(table.childNode(withName:"Plane_007",recursively:true),"shell")
    let g=try unwrap(body.geometry,"geometry")
    let mats=g.materials
    let wi=try unwrap(mats.firstIndex{$0.name=="White"},"white")
    let li=try unwrap(mats.firstIndex{$0.name=="MG_Gold"},"leg")
    let w=g.elements[wi], c=w.indicesChannelCount
    try need(g.elements.count==mats.count && g.elements[li].primitiveCount==65824 &&
        leg.geometry?.elements.first?.primitiveCount==16143 && leg.geometry?.materials.first?.name=="MG_Gold","layout")
    let wood=try String(contentsOf:output.appendingPathComponent("wood.surface"),encoding:.utf8)
    table.enumerateChildNodes { n,_ in
        for m in n.geometry?.materials ?? [] {
            if m.name=="MG_Gold" {
                m.metalness.contents=Float(0);m.roughness.contents=Float(0.68);m.specular.contents=Float(0.25)
                m.lightingModel = .constant
                m.diffuse.contents=NSColor(srgbRed:0.34,green:0.22,blue:0.14,alpha:1)
                m.shaderModifiers=[.surface:wood]
            }
            if ["MG_Gold","Wood","BlackWood"].contains(m.name ?? "") {
                m.isDoubleSided=false;m.cullMode = .back
            }
        }
    }
    leg.renderingOrder = -1
    let si=try unwrap(g.sources.firstIndex{$0.semantic == .vertex},"position")
    let s=g.sources[si], ch=g.geometrySourceChannels?[si].intValue ?? 0
    try need(s.usesFloatComponents && s.bytesPerComponent==4 && s.componentsPerVector==3 && ch<c,"layout")
    let data=s.data
    let faces=try PocketLeatherMesh.decode(w)
    var bins=[Int](repeating:0,count:6), keep=[[UInt32]](), retained=0
    for face in faces {
        var region=Set<Int>()
        for j in stride(from:ch,to:face.count,by:c) {
            let off=s.dataOffset+Int(face[j])*s.dataStride
            let p=data.withUnsafeBytes { (b:UnsafeRawBufferPointer) -> SIMD3<Float> in
                SIMD3(b.loadUnaligned(fromByteOffset:off,as:Float.self),
                      b.loadUnaligned(fromByteOffset:off+4,as:Float.self),
                      b.loadUnaligned(fromByteOffset:off+8,as:Float.self))
            }
            let v=body.simdConvertPosition(p,to:nil)
            let nearBag=abs(v.z)>0.55 && (abs(v.x)<0.15 || abs(v.x)>1.15) && v.y<0.817
            region.insert(nearBag ? (v.z>0 ? 3:0)+(v.x < -1 ? 0 : v.x>1 ? 2:1) : -1)
        }
        try need(region.count==1,"mixed white polygon")
        let n=face.count/c-2
        if region.first!<0 {keep.append(face);retained+=n} else {bins[region.first!]+=n}
    }
    print("white",bins,retained);fflush(stdout)
    try need(bins==[16254,16424,16254,16254,16424,16254] && retained==2250,"Blender parity")
    let words=keep.map{UInt32($0.count/c)}+keep.flatMap{$0}
    let part=SCNGeometryElement(data:words.withUnsafeBytes{Data($0)},primitiveType:.polygon,
        primitiveCount:keep.count,indicesChannelCount:c,interleavedIndicesChannels:true,bytesPerIndex:4)
    let back=try PocketLeatherMesh.decode(part)
    try need(back==keep,"retained index streams")
    var variants=[g]
    for arm in 1...3 {
        let indices=g.elements.indices.filter{arm&1==0 || $0 != li}
        let elements=indices.map{$0==wi && arm&2 != 0 ? part:g.elements[$0]}
        let h=SCNGeometry(sources:g.sources,elements:elements,sourceChannels:g.geometrySourceChannels)
        h.materials=indices.map{mats[$0]}
        try need(h.elements.count==indices.count && h.materials.map{$0.name}==indices.map{mats[$0].name},"mapping")
        variants.append(h)
    }
    try write(["device":device.name,"alignment":f.scene.alignment,"bins":bins,"retained":retained,
        "keptIndexSHA":sha(part.data),"materials":variants.map{$0.materials.map{$0.name ?? "?"}}],route+"-mesh.json")
    return { arm in
        SCNTransaction.begin();SCNTransaction.disableActions=true
        body.geometry=variants[arm];leg.isHidden=arm&1==1
        SCNTransaction.commit();SCNTransaction.flush()
        precondition(body.geometry===variants[arm] && leg.isHidden==(arm&1==1))
    }
}
func experiment(_ route:String) throws {
    let f=try Fixture(route), t=f.target
    let set=try isolate(f,route)
    let balls=try (0..<16).map{try unwrap(f.scene.scene.rootNode.childNode(withName:"motionBall"+String($0),recursively:false),"ball")}
    let names=["A","B","C","D","A2"]
    let keys=["third","edge","high","yaw","roll","spread"]
    let base=[0,1,4,2,3]
    var checks=[String:[[String]]](),diffs=[String:[[String:Int]]]()
    for k in keys+["under"] {
        try autoreleasepool {
            var ids=[[String]](),diff=[[String:Int]](),original=Data()
            for a in [0,1,2,3,0] {
                set(a)
                show(f,balls,State(k,0))
                _=try t.batch(6)
                let img=try t.read()
                if ids.isEmpty {original=img;try need(counts(img)["uniqueRGB"]!>100,"empty")}
                if ids.count==4 {try need(img==original,"A restoration "+k)}
                if route=="W30" && ["under","high","third","edge"].contains(k) && ids.count<4 {
                    try t.save(img,k+"-"+names[a])
                }
                diff.append(difference(original,img))
                show(f,balls,State(k,11))
                _=try t.batch(2)
                ids.append([sha(img),sha(try t.read())])
            }
            try need(ids[0]==ids[4],"back")
            if k=="under" {try need(diff[1]["changedPixels"]!>1000 && diff[2]["changedPixels"]!>100,"visibility")}
            checks[k]=ids;diffs[k]=diff
            print(route,k,diff.map{$0["changedPixels"]!});fflush(stdout)
        }
    }
    try write(["checks":checks,"diffs":diffs],route+"-audit.json")
    var rows=[[String:Any]]()
    for r in 0..<10 {
        for l in keys.indices {
            let key=keys[(l+r)%keys.count]
            let seq=(0..<12).map{State(key,$0)}
            var order=base.map{($0+r)%5}
            if r>=5 {order.reverse()}
            for label in order {
                try autoreleasepool {
                    let a=label%4
                    set(a)
                    show(f,balls,seq[0])
                    let warm=try t.batch(4)
                    let first=sha(try t.read())
                    try need(first==checks[key]![a][0],"warm "+key+names[label])
                    var samples=[Double](),sync=[Double]()
                    for x in seq {
                        let start=CACurrentMediaTime()
                        show(f,balls,x)
                        let prep=(CACurrentMediaTime()-start)*1000
                        let m=try t.frame()
                        try need(m.gpu.isFinite && m.gpu>0 && f.scene.eye.simdTransform==x.camera,"frame")
                        samples.append(m.gpu);sync.append(prep+m.syncWall)
                    }
                    let tail=sha(try t.read())
                    try need(tail==checks[key]![a][1],"end "+key+names[label])
                    rows.append(["round":r,"key":key,"arm":names[label],"first":first,"tail":tail,
                        "inputs":seq.map{$0.digest},"gpu":samples,"sync":sync,"warm":warm.map{$0.gpu},
                        "thermal":ProcessInfo.processInfo.thermalState.rawValue])
                }
            }
        }
        try write(rows,route+"-time.json")
        print(route,"round",r+1,rows.count);fflush(stdout)
    }
}
for route in ["W30","B3"] {try autoreleasepool {try experiment(route)}}
