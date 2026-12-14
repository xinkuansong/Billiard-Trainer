// This decides which pipeline to bind. It never drops a light or alters visibility.
func route(_ world:simd_float4x4,_ data:Data,_ capped:Bool=false)->String {
    func xyz(_ v:V)->SIMD3<Float>{SIMD3(v.x,v.y,v.z)}
    let eye=xyz(world.columns.3),h=eye.y-0.8
    guard h>0, h.isFinite else {return "W"}
    let half=SIMD2<Float>(0.085,0.056),step=half/sqrt(Float(3))
    return data.withUnsafeBytes { raw -> String in
        let balls=raw.bindMemory(to:V.self)
        var work:Float=0
        for b in balls {
            guard b.w.isFinite else {return "W"}
            if b.w<=0 {continue}
            guard abs(b.z-0.028575)<0.00001,abs(b.x)<=1.27,abs(b.y)<=0.635 else {return "W"}
            var contribution:Float=0
            for i in 0..<4 {
                let q=SIMD2(b.x,b.y)*1.02+SIMD2(i&1==0 ? -step.x:step.x,i&2==0 ? -step.y:step.y)
                let cut=q+(SIMD2(eye.x,eye.z)-q)*(0.036594/h)
                if !capped && (abs(cut.x)>=1.27 || abs(cut.y)>=0.635) {continue}
                if abs(q.x)>=1.27 || abs(q.y)>=0.635 {continue}
                let d=SIMD3<Float>(q.x,0.8,q.y)-eye
                let z = -simd_dot(d,xyz(world.columns.2))
                if z<=0.5 || simd_length_squared(d)*0.0025>h*h {continue}
                if abs(simd_dot(d,xyz(world.columns.0)))*capture[4].x>z || abs(simd_dot(d,xyz(world.columns.1)))*capture[5].y>z {continue}
                var n=0,m=0
                for other in balls where other.w>0 {
                    let x=SIMD2(other.x,other.y),a=q-1.02*x
                    if abs(a.x)<half.x && abs(a.y)<half.y {n+=1}
                    let r:Float=0.028575+0.05715/2.14285*(simd_length(x)+3.093134633)
                    if simd_length_squared(q-x)<r*r {m+=1}
                }
                if n==0 {return "W"}
                contribution += (Float(m)/Float(n)-0.38)*h*capture[4].x*capture[5].y/(4*z*z*z)*(half.x*half.y)
            }
            work += capped ? min(0.005,contribution):contribution
        }
        return work >= (capped ? 0.025:0.030) ? "R":"W"
    }
}
