// Per-frame dispatch. A projected density estimates the work in surviving columns.
func route(_ world:simd_float4x4,_ data:Data,_ smooth:Bool=true)->String {
    func xyz(_ v:V)->SIMD3<Float>{SIMD3(v.x,v.y,v.z)}
    let eye=xyz(world.columns.3),h=eye.y-0.8
    guard h>0, h.isFinite else {return "W"}
    return data.withUnsafeBytes { raw -> String in
        let balls=raw.bindMemory(to:V.self)
        var pressure:Float=0
        for i in balls.indices {
            let b=balls[i]
            guard b.w.isFinite else {return "W"}
            if b.w<=0 {continue}
            guard abs(b.z-0.028575)<0.00001,abs(b.x)<=1.27,abs(b.y)<=0.635 else {return "W"}
            let d=SIMD3<Float>(b.x,0.8,b.y)-eye
            let z = -simd_dot(d,xyz(world.columns.2))
            let dx=z/capture[4].x-abs(simd_dot(d,xyz(world.columns.0)))
            let dy=z/capture[5].y-abs(simd_dot(d,xyz(world.columns.1)))
            let margin=min(min(dx,dy),min(z-0.5,20*h-simd_length(d)))
            let coverage:Float=smooth ? min(1,max(0,0.5+margin/0.097)):(margin<0 ? 0:1)
            if coverage==0 {continue}
            let depth=max(0.5,z)
            let a=coverage*h*capture[4].x*capture[5].y/(4*depth*depth*depth)
            var m:Float=1,c:Float=1
            for j in balls.indices where j != i && balls[j].w>0 {
                let q=balls[j]
                let delta=SIMD2(b.x-q.x,b.y-q.y)
                let r2=simd_length_squared(delta)
                if r2>0.05 {continue} // sqrt(.05) exceeds max ball footprint + .0485
                let r:Float=0.028575+0.05715/2.14285*(simd_length(SIMD2(q.x,q.y))+3.093134633)
                let dist=sqrt(r2),x=min(1,dist/0.097)
                m += min(1,max(0,(r+0.0485-dist)/0.097))
                c += (1-x)*(1-x/3-x*x/3)
            }
            pressure += a*m/c
        }
        return pressure<=2 ? "W":"R"
    }
}
