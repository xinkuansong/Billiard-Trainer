func preferColumns(_ world:simd_float4x4,_ balls:Data)->Bool {
    let eye=SIMD3<Float>(world.columns.3.x,world.columns.3.y,world.columns.3.z)
    let h=eye.y-0.8
    if h<=0 {return false}
    var sum:Float=0
    balls.withUnsafeBytes { bytes in
        for b in bytes.bindMemory(to:V.self) where b.w>0 {
            if abs(b.z-0.028575)>0.00001 {sum = -.infinity;return}
            let d=SIMD3<Float>(b.x,0.8,b.y)-eye
            let depth = -simd_dot(d,SIMD3<Float>(world.columns.2.x,world.columns.2.y,world.columns.2.z))
            if depth < 0.5 || simd_length_squared(d)*0.0025>h*h {continue}
            if abs(simd_dot(d,SIMD3<Float>(world.columns.0.x,world.columns.0.y,world.columns.0.z)))*capture[4].x>depth {continue}
            if abs(simd_dot(d,SIMD3<Float>(world.columns.1.x,world.columns.1.y,world.columns.1.z)))*capture[5].y>depth {continue}
            sum += 1/(depth*depth*depth)
        }
    }
    return sum*h*capture[4].x*capture[5].y>4
}
