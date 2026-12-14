import Foundation
import Metal
let dev=MTLCreateSystemDefaultDevice()!
let queue=dev.makeCommandQueue()!
let root=URL(fileURLWithPath:CommandLine.arguments[1])
let work=URL(fileURLWithPath:CommandLine.arguments[2])
let data=try Data(contentsOf:work.appendingPathComponent("fixed.bin"))
let input=data.withUnsafeBytes { dev.makeBuffer(bytes:$0.baseAddress!,length:$0.count,options:.storageModeShared)! }
let n=data.count/32
precondition(n>0 && data.count==32*n)
for fast in [false,true] {
    for key in ["W","M","T","P"] {
        let options=MTLCompileOptions()
        if #available(macOS 15.0, *) { options.mathMode=fast ? .fast : .safe }
        else { options.fastMathEnabled=fast }
        let code=try String(contentsOf:root.appendingPathComponent(key+".metal"),encoding:.utf8)
        let lib=try dev.makeLibrary(source:code, options:options)
        let pipeline=try dev.makeComputePipelineState(function:lib.makeFunction(name:"irradiance")!)
        let result=dev.makeBuffer(length:4*n,options:.storageModeShared)!
        let cb=queue.makeCommandBuffer()!
        let enc=cb.makeComputeCommandEncoder()!
        enc.setComputePipelineState(pipeline)
        enc.setBuffer(input,offset:0,index:0)
        enc.setBuffer(result,offset:0,index:1)
        enc.dispatchThreads(MTLSize(width:n,height:1,depth:1),threadsPerThreadgroup:MTLSize(width:128,height:1,depth:1))
        enc.endEncoding()
        cb.commit()
        cb.waitUntilCompleted()
        precondition(cb.status == .completed)
        try Data(bytes:result.contents(),count:n*4).write(to:work.appendingPathComponent(key+(fast ? "-fast":"-safe")+".f32"))
    }
}
print(dev.name,n,"samples", "safe and fast")
