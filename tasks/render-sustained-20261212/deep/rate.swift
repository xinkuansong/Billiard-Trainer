import Metal
import Foundation
let root=URL(fileURLWithPath:CommandLine.arguments[1])
let work=URL(fileURLWithPath:CommandLine.arguments[2])
let test=CommandLine.arguments[3]=="validate"
let device=MTLCreateSystemDefaultDevice()!
let queue=device.makeCommandQueue()!
let data=try Data(contentsOf:work.appendingPathComponent("samples"))
let count=data.count/48
precondition(count%32==0 && data.count==48*count)
let source=data.withUnsafeBytes { device.makeBuffer(bytes:$0.baseAddress!,length:$0.count,options:.storageModeShared)! }
let result=device.makeBuffer(length:count*4,options:.storageModeShared)!
let lib=try device.makeLibrary(source:String(contentsOf:root.appendingPathComponent("rate.metal"),encoding:.utf8),options:nil)
let pipelines=try (0..<3).map{ i in
    let values=MTLFunctionConstantValues()
    var k=UInt32(i)
    values.setConstantValue(&k,type:.uint,index:0)
    let p=try device.makeComputePipelineState(function:lib.makeFunction(name:"rate",constantValues:values))
    precondition(p.threadExecutionWidth==32)
    return p
}
var log=[[String:Any]]()
let orders=test ? ["012"]:["012","000","012","120","201","210","102","021","000","021","102","210","201","120","012","000"]
for (idx,order) in orders.enumerated(){
    for key in order{
        let k=key.wholeNumberValue!
        let cb=queue.makeCommandBuffer()!
        let e=cb.makeComputeCommandEncoder()!
        e.setComputePipelineState(pipelines[k])
        e.setBuffer(source,offset:0,index:0)
        e.setBuffer(result,offset:0,index:1)
        e.dispatchThreads(MTLSize(width:count,height:1,depth:1),threadsPerThreadgroup:MTLSize(width:128,height:1,depth:1))
        e.endEncoding()
        cb.commit()
        cb.waitUntilCompleted()
        precondition(cb.status == .completed && cb.gpuEndTime>cb.gpuStartTime)
        let url=work.appendingPathComponent(String(k)+".bin")
        let buf=Data(bytes:result.contents(),count:count*4)
        if test {try buf.write(to:url)}
        else {
            let ref=try Data(contentsOf:url)
            precondition(buf==ref)
            log.append(["i":idx,"method":k,"ms":(cb.gpuEndTime-cb.gpuStartTime)*1000,
                        "thermal":ProcessInfo.processInfo.thermalState.rawValue])
        }
    }
}
if !test {
    try JSONSerialization.data(withJSONObject:log,options:[.sortedKeys,.prettyPrinted]).write(to:root.appendingPathComponent("timing.json"))
}
