// Harness waits for completion after every command. A live host needs one list per in-flight frame.
func compact(_ balls:Data,_ eye:V,_ ptr:UnsafeMutablePointer<UInt16>) {
    let f=max(Float(0),min(1,(1.18-eye.y)/0.23)),w=f*f*(3-2*f)
    func axis(_ m:Int,_ e:Float,_ a:Float)->[Float] {
        let l=(-e-a)/(1+w*abs(-e-a)),h=(e-a)/(1+w*abs(e-a))
        return (0...m).map{i in
            let r=l+(h-l)*(Float(i)/Float(m))
            return a+r/(1-w*abs(r))
        }
    }
    let x=axis(64,1.27,eye.x),z=axis(32,0.635,eye.z)
    var rows=[SIMD2<UInt64>](repeating:.zero,count:33)
    balls.withUnsafeBytes { bytes in
        for b in bytes.bindMemory(to:V.self) where b.w>0 {
            let h=b.z+0.028575
            let r=abs(0.028575+h/max(0.01,2.2-h)*(hypotf(b.x,b.y)+3.0931346))+0.00005
            for j in 0...32 {
                let dz=max(0,z[max(0,j-1)]-b.y,b.y-z[min(32,j+1)])
                if h<2.2 && dz>r {continue}
                for i in 0...64 {
                    let dx=max(0,x[max(0,i-1)]-b.x,b.x-x[min(64,i+1)])
                    if h>=2.2 || dx*dx+dz*dz<=r*r {rows[j][i/64] |= UInt64(1) << (i%64)}
                }
            }
        }
    }
    var n=0
    for (j,row) in rows.enumerated() {
        for k in 0...1 {
            var bits=row[k]
            while bits != 0 {
                n+=1
                ptr[n]=UInt16(j*65+k*64+bits.trailingZeroBitCount)
                bits &= bits-1
            }
        }
    }
    ptr[0]=UInt16(n)
}
let lists=d.makeBuffer(length:4292,options:.storageModeShared)!
let ptr=lists.contents().assumingMemoryBound(to:UInt16.self)
let queueLib=try d.makeLibrary(source:String(contentsOf:ev.appendingPathComponent("queue.metal"),encoding:.utf8),options:nil)
func makeCompute(_ k:String)throws->MTLComputePipelineState {
    try d.makeComputePipelineState(function:queueLib.makeFunction(name:k)!)
}
let gather=try makeCompute("collect"),sparse=try makeCompute("sparse"),dense=try makeCompute("dense")
let masked=try makeCompute("masked"),poison=try makeCompute("poison")
