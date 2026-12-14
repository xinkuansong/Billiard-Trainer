typealias V = SIMD4<Float>
let fallback = V(-Float.greatestFiniteMagnitude,Float.greatestFiniteMagnitude,
                 -Float.greatestFiniteMagnitude,Float.greatestFiniteMagnitude)
func box(_ balls:[V]) -> V {
    guard balls.count==16 else {return fallback}
    var a = V(2,-2,2,-2)
    for b in balls {
        guard b.x.isFinite && b.y.isFinite && b.z.isFinite && b.w.isFinite else {return fallback}
        if b.w<=0 {continue}
        guard abs(b.x)<=1.5 && abs(b.y)<=0.75 && b.z>=0 && b.z<=0.03125 else {return fallback}
        a.x=min(a.x,b.x); a.y=max(a.y,b.x)
        a.z=min(a.z,b.y); a.w=max(a.w,b.y)
    }
    return a.x>a.y ? fallback : a+V(-0.1875,0.1875,-0.1875,0.1875)
}
func payload(_ balls:[V],_ padded:Bool) -> Data {
    var data=balls.withUnsafeBytes {Data($0)}
    if padded {
        var bounds=box(balls)
        withUnsafeBytes(of:&bounds) {data.append(contentsOf:$0)}
    }
    return data
}
func upload(_ scene:SceneFixture,_ b:[V],_ padded:Bool) {
    let data=payload(b,padded)
    for m in scene.mats {m.setValue(data as NSData,forKey:"contactUniforms")}
    SCNTransaction.flush()
}
func verifyBounds() throws {
    let q=try unwrap(device.makeCommandQueue(),"queue")
    let source=try String(contentsOf: output.appendingPathComponent("check.metal"),encoding:.utf8)
    let fixtures=(0...12).map(ballsAt)
    let all=fixtures.map{box($0)}
    precondition(all[0] != fallback && all[6]==fallback && all[7]==fallback && all[8] != fallback)
    precondition(all[9]==V(-0.1875,0.1875,-0.1875,0.1875) && all[9]==all[10])
    precondition(all[11] != fallback && all[12]==fallback)
    for bad in [V(0,0,0,.nan), V(.infinity,0,0,1),V(0,-0.751,0,1),V(0,0,-0.01,1),V(0,0,Float(0.03125).nextUp,1)] {
        var f=fixtures[9];f[5]=bad;precondition(box(f)==fallback)
    }
    var reports=[[String:Any]]()
    for fast in [false,true] {
        let opt=MTLCompileOptions();opt.mathMode=fast ? .fast : .safe
        let lib=try device.makeLibrary(source:source,options:opt)
        let shaders=try ["original","candidate"].map {name in
            try device.makeComputePipelineState(function:try unwrap(lib.makeFunction(name:name),"function"))
        }
        for (k,balls) in fixtures.enumerated() {
            let rect=all[k]
            var pts=[SIMD2<Float>]()
            for i in 0..<512 {
                for j in 0..<256 { pts.append(SIMD2(Float(i)/128-2,Float(j)/128-1)) }
            }
            if rect != fallback {
                for p in [rect.x,rect.y] { for v in [p.nextDown,p,p.nextUp] {pts.append(SIMD2(v,(rect.z+rect.w)*0.5))} }
                for p in [rect.z,rect.w] { for v in [p.nextDown,p,p.nextUp] {pts.append(SIMD2((rect.x+rect.y)*0.5,v))} }
            }
            for b in balls where b.w>0 {
                let t=b.z+0.028575
                let radius:Float=0.028575+t/max(0.01,2.2-t)*(hypot(b.x,b.y)+3.0931346330254206)
                for sign:Float in [-1,1] {
                    let x=b.x+sign*radius, z=b.y+sign*radius
                    for v in [x.nextDown,x,x.nextUp] {pts.append(SIMD2(v,b.y))}
                    for v in [z.nextDown,z,z.nextUp] {pts.append(SIMD2(b.x,v))}
                }
            }
            let input=pts.withUnsafeBytes {device.makeBuffer(bytes:$0.baseAddress!,length:$0.count,options:.storageModeShared)!}
            var results=[[UInt32]]()
            for (j,ps) in shaders.enumerated() {
                let out=device.makeBuffer(length:pts.count*4,options:.storageModeShared)!
                memset(out.contents(),255,out.length)
                let cb=q.makeCommandBuffer()!, enc=cb.makeComputeCommandEncoder()!
                enc.setComputePipelineState(ps);enc.setBuffer(input,offset:0,index:0)
                payload(balls,j==1).withUnsafeBytes {enc.setBytes($0.baseAddress!,length:$0.count,index:1)}
                enc.setBuffer(out,offset:0,index:2)
                enc.dispatchThreads(MTLSize(width:pts.count,height:1,depth:1),threadsPerThreadgroup:MTLSize(width:ps.threadExecutionWidth,height:1,depth:1))
                enc.endEncoding();cb.commit();cb.waitUntilCompleted();try done(cb)
                results.append(Array(UnsafeBufferPointer(start:out.contents().assumingMemoryBound(to:UInt32.self),count:pts.count)))
            }
            var skipped=0,near=0,wrong=0
            for (i,p) in pts.enumerated() {
                let skip=p.x<rect.x || p.x>rect.y || p.y<rect.z || p.y>rect.w
                if skip {skipped+=1}
                if results[0][i]==1 {near+=1}
                if results[0][i]>1 || (skip && results[0][i]==1) || results[1][i] != results[0][i]+(skip ? 2:0) {wrong+=1}
            }
            reports.append(["fast":fast,"k":k,"n":pts.count,"near":near,"skipped":skipped,"wrong":wrong])
            try write(reports,"classification.json")
            try need(wrong==0 && (k==7 ? near==0 : near>0) && (rect==fallback ? skipped==0 : skipped>0),"classification k=\(k) fast=\(fast) wrong=\(wrong)")
        }
    }
}
try verifyBounds()
