let packed=try ["pval","pidx","prow","pspan"].map{try from(output.appendingPathComponent($0+".bin"))}
let compact=device.makeBuffer(length:244*2176*4,options:.storageModePrivate)!
let groups=try ["features16","packed16","normalize16","tile16"].map{
    try device.makeComputePipelineState(function:library.makeFunction(name:$0)!)
}
precondition(groups[3].maxTotalThreadsPerThreadgroup>=256)
let validation=CommandLine.arguments[4]=="verify"
func run(_ i:Int,_ arm:String,_ samples:MTLBuffer?=nil,_ dst:MTLBuffer?=nil) ->Double {
    let cmd=queue.makeCommandBuffer()!
    func draw(_ k:Int,_ buffers:[MTLBuffer],_ w:Int=2145,_ h:Int=1){
        let p=k>=5 ? groups[k-5]:pipelines[k]
        let e=cmd.makeComputeCommandEncoder()!
        e.setComputePipelineState(p)
        for (j,b) in buffers.enumerated(){
            if b === eyes {e.setBytes(b.contents().advanced(by:i*16),length:16,index:j)}
            else{e.setBuffer(b,offset:0,index:j)}
        }
        if k==3 || k==4 {e.setTexture(texture,index:0)}
        if k==8 {e.dispatchThreadgroups(MTLSize(width:68,height:1,depth:1),threadsPerThreadgroup:MTLSize(width:256,height:1,depth:1))}
        else {e.dispatchThreads(MTLSize(width:w,height:h,depth:1),threadsPerThreadgroup:MTLSize(width:128,height:1,depth:1))}
        e.endEncoding()
    }
    if let data=samples,let answer=dst{
        draw(4,[data,eyes,answer],data.length/40)
    }else{
        if arm=="W"{
            draw(0,[basis,eyes])
            draw(1,[basis]+sparse+[result],2145,20)
            draw(2,[basis,result])
        }else if arm=="P"{
            draw(5,[compact,eyes])
            draw(6,packed+[result,compact],2145,20)
            draw(7,[compact,result])
        }else{
            draw(8,packed+[result,eyes])
        }
        draw(3,[result])
    }
    cmd.commit();cmd.waitUntilCompleted()
    precondition(cmd.status == .completed && cmd.gpuEndTime>cmd.gpuStartTime)
    return (cmd.gpuEndTime-cmd.gpuStartTime)*1000
}
if validation{
    for i in 0..<count {
        try autoreleasepool{
            let x=try from(work.appendingPathComponent("x"+String(i)))
            let b=device.makeBuffer(length:x.length/10,options:.storageModeShared)!
            for arm in ["W","P","T"] {
                _=run(i,arm)
                _=run(i,arm,x,b)
                try Data(bytes:b.contents(),count:b.length).write(to:output.appendingPathComponent(arm+String(i)))
            }
        }
    }
}else{
    var rows=[[String:Any]]()
    for j in 0..<36{for a in ["W","P","T"]{_=run(j,a)}}
    for turn in 0..<12 {
        let labels=["WWPWTW","WTWPWW","WWTWPW","WPWTWW"][turn%4]
        for ch in labels {
            let a=String(ch)
            let thermal=ProcessInfo.processInfo.thermalState.rawValue
            precondition(thermal<2)
            var ms=[Double]()
            for j in -3..<12 {
                let t=autoreleasepool{run([0,2,7,8,11,28,44,45,47,48,50,51][(j+12+turn)%12],a)}
                if j>=0 {ms.append(t)}
            }
            rows.append(["arm":a,"gpu":ms,"turn":turn,"thermal":thermal])
        }
    }
    let summary:[String:Any]=["device":device.name,"rows":rows,"grid":texture.allocatedSize,"basis":basis.length,"compact":compact.length,"intermediate":result.length,"tile":groups[3].staticThreadgroupMemoryLength]
    try JSONSerialization.data(withJSONObject:summary,options:[.prettyPrinted,.sortedKeys]).write(to:output.appendingPathComponent("cost.json"))
}
