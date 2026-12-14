import Foundation
import Metal

let device=MTLCreateSystemDefaultDevice()!
let queue=device.makeCommandQueue()!
let output=URL(fileURLWithPath:CommandLine.arguments[1])
let work=URL(fileURLWithPath:CommandLine.arguments[2])
let count=Int(CommandLine.arguments[3])!
let options=MTLCompileOptions()
if #available(macOS 15.0,*) { options.mathMode = .fast }
let library=try device.makeLibrary(source:String(contentsOf:output.appendingPathComponent("field.metal"),encoding:.utf8),options:options)
let pipelines=try ["features","multiply15","normalize15","balance15","read15"].map{
    try device.makeComputePipelineState(function:library.makeFunction(name:$0)!)
}
let shape=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Float,width:65,height:33,mipmapped:false)
shape.textureType = .type2DArray
shape.arrayLength=5
shape.storageMode = .private
shape.usage=[.shaderRead,.shaderWrite]
let texture=device.makeTexture(descriptor:shape)!
func from(_ path:URL) throws ->MTLBuffer{
    let data=try Data(contentsOf:path)
    return data.withUnsafeBytes{device.makeBuffer(bytes:$0.baseAddress!,length:$0.count,options:.storageModeShared)!}
}
let sparse=try ["value","index","row","range"].map{try from(output.appendingPathComponent($0+".bin"))}
let eyes=try from(output.appendingPathComponent("eyes.bin"))
let basis=device.makeBuffer(length:481*2176*4,options:.storageModePrivate)!
let result=device.makeBuffer(length:2145*20*4,options:.storageModePrivate)!
func run(_ i:Int,_ samples:MTLBuffer?,_ dst:MTLBuffer?) -> Double {
    let cmd=queue.makeCommandBuffer()!
    func draw(_ k:Int,_ buffers:[MTLBuffer],_ w:Int=2145,_ h:Int=1){
        let p=pipelines[k]
        let e=cmd.makeComputeCommandEncoder()!
        e.setComputePipelineState(p)
        for (j,b) in buffers.enumerated(){
            if b === eyes {
                e.setBytes(b.contents().advanced(by:i*16),length:16,index:j)
            }else{e.setBuffer(b,offset:0,index:j)}
        }
        if k>=3 {e.setTexture(texture,index:0)}
        e.dispatchThreads(MTLSize(width:w,height:h,depth:1),threadsPerThreadgroup:MTLSize(width:128,height:1,depth:1))
        e.endEncoding()
    }
    if let data=samples,let answer=dst{
        draw(4,[data,eyes,answer],data.length/40)
    }else{
        draw(0,[basis,eyes])
        draw(1,[basis]+sparse+[result],2145,20)
        draw(2,[basis,result])
        draw(3,[result])
    }
    cmd.commit()
    cmd.waitUntilCompleted()
    precondition(cmd.status == .completed && cmd.gpuEndTime>cmd.gpuStartTime,"command failed")
    return (cmd.gpuEndTime-cmd.gpuStartTime)*1000
}
var rows=[[String:Any]]()
for j in 0..<8 { _=run(j,nil,nil) }
for loop in 0..<3 {
    for t in 0..<count {
        let i=loop==1 ? count-1-t:t
        let thermal=ProcessInfo.processInfo.thermalState.rawValue
        precondition(thermal<2)
        let ms=autoreleasepool {run(i,nil,nil)}
        rows.append(["i":i,"gpu":ms,"loop":loop,"thermal":thermal])
    }
}
for i in 0..<count {
    try autoreleasepool {
        let x=try from(work.appendingPathComponent("x"+String(i)))
        let b=device.makeBuffer(length:x.length/10,options:.storageModeShared)!
        _=run(i,nil,nil)
        _=run(i,x,b)
        try Data(bytes:b.contents(),count:b.length).write(to:output.appendingPathComponent("y"+String(i)))
    }
}
let summary:[String:Any]=["device":device.name,"rows":rows,"grid":texture.allocatedSize,"basis":basis.length,"intermediate":result.length]
try JSONSerialization.data(withJSONObject:summary,options:[.sortedKeys,.prettyPrinted]).write(to:output.appendingPathComponent("cost.json"))
