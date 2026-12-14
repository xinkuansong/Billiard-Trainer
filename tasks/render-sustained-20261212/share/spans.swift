import Metal
import Foundation

let root=URL(fileURLWithPath:CommandLine.arguments[1])
let work=URL(fileURLWithPath:CommandLine.arguments[2])
let mode=CommandLine.arguments[3]
let device=MTLCreateSystemDefaultDevice()!
let queue=device.makeCommandQueue()!
let binary=try Data(contentsOf:work.appendingPathComponent("states.f32"))
let states=binary.withUnsafeBytes { device.makeBuffer(bytes:$0.baseAddress!,length:$0.count,options:.storageModeShared)! }
let size=76*76*16
let table=device.makeBuffer(length:16*size,options:.storageModeShared)!
let code=try String(contentsOf:root.appendingPathComponent("spans.metal"),encoding:.utf8)
var record=[[String:Any]]()
for fast in (mode=="validate" ? [false,true] : [true]) {
    let opts=MTLCompileOptions()
    if #available(macOS 15.0, *) { opts.mathMode=fast ? .fast : .safe }
    else {opts.fastMathEnabled=fast}
    let lib=try device.makeLibrary(source:code,options:opts)
    let ps=try device.makeComputePipelineState(function:lib.makeFunction(name:"spans")!)
    precondition(ps.threadExecutionWidth==32)
    func run(_ state:Int,_ count:Int) throws ->Double {
        var first=UInt32(count==1 ? 7 : 0)
        let cb=queue.makeCommandBuffer()!
        let e=cb.makeComputeCommandEncoder()!
        e.setComputePipelineState(ps)
        e.setBuffer(states,offset:state*256,index:0)
        e.setBuffer(table,offset:0,index:1)
        e.setBytes(&first,length:4,index:2)
        e.dispatchThreadgroups(MTLSize(width:count*152,height:1,depth:1),threadsPerThreadgroup:MTLSize(width:32,height:1,depth:1))
        e.endEncoding()
        cb.commit()
        cb.waitUntilCompleted()
        precondition(cb.status == .completed && cb.gpuEndTime>cb.gpuStartTime)
        return (cb.gpuEndTime-cb.gpuStartTime)*1000
    }
    if mode=="validate" {
        for i in 0..<binary.count/256 {
            _=try run(i,i==6 ? 1:16)
            try Data(bytes:table.contents(),count:size*16).write(to:work.appendingPathComponent("\(fast)-\(i).bin"))
        }
    } else {
        for i in 0..<36 {
            let n=[1,16,16,1][i%4]
            let state=[3,4,3,4][i%4]
            let ms=try run(state,n)
            if i>=4 {record.append(["state":state,"slots":n,"ms":ms,"thermal":ProcessInfo.processInfo.thermalState.rawValue])}
        }
        let result:[String:Any]=["device":device.name,"bytes":table.allocatedSize,"msPerCommand":record]
        try JSONSerialization.data(withJSONObject:result,options:[.prettyPrinted,.sortedKeys]).write(to:root.appendingPathComponent("time.json"))
    }
}
