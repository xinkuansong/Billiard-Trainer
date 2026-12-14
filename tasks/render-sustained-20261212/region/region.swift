// Frozen rig only. Invalid input always uses the original shader.
func eligible(_ b:V)->Bool {
    b.w.isFinite && (b.w<=0 || (abs(b.x)<=1.27 && abs(b.y)<=0.635 && abs(b.z-0.028575)<=0.00001))
}
func bounds13(_ view:simd_float4x4, _ proj:simd_float4x4, _ bytes:Data)->SIMD2<Int32>{
    let all=SIMD2<Int32>(0,1640)
    var lower:Float=1640,upper:Float=0
    let vp=simd_mul(proj,view)
    return bytes.withUnsafeBytes { raw -> SIMD2<Int32> in
        for b in raw.bindMemory(to:V.self) {
            guard eligible(b) else {return all}
            if b.w<=0 {continue}
            for i in 0..<8 {
                let x=b.x+(i&1==0 ? -0.152:0.152)
                let z=b.y+(i&2==0 ? -0.152:0.152)
                let point=V(x,i&4==0 ? 0.742:0.839,z,1)
                let q=simd_mul(vp,point)
                if !(q.w>0.08 && q.w.isFinite && q.y.isFinite) {return all}
                let y=820*(1-q.y/q.w)
                lower=min(lower,y)
                upper=max(upper,y)
            }
        }
        let start=Int32(max(0,lower-8)),end=Int32(min(1640,upper+9))
        return SIMD2(min(start,end),end)
    }
}
func bind13(_ e:MTLRenderCommandEncoder,_ bytes:Data){
    var mask=[UInt64](repeating:0,count:32)
    bytes.withUnsafeBytes { raw in
        for b in raw.bindMemory(to:V.self) {
            if !eligible(b) {mask=[UInt64](repeating:UInt64.max,count:32);break}
            if b.w<=0 {continue}
            let ix=Int((2+b.x-0.151)*16),jx=Int((2+b.x+0.151)*16)
            let iz=Int((1+b.y-0.151)*16),jz=Int((1+b.y+0.151)*16)
            let word=(UInt64.max << ix) & (UInt64.max >> (63-jx))
            for i in iz...jz {mask[i] |= word}
        }
    }
    mask.withUnsafeBytes {e.setFragmentBytes($0.baseAddress!,length:256,index:2)}
}
