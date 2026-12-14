    let group=MTLSize(width:64,height:1,depth:1)
    let full=MTLSize(width:65,height:33,depth:2)
    let square=MTLSize(width:8,height:8,depth:1)
    let cpu=current=="D",gpu=current=="G"
    if cpu {compact(balls,eye,ptr)}
    if gpu {
        let a=cb.makeComputeCommandEncoder()!
        a.setComputePipelineState(gather)
        a.setBytes(&eye,length:16,index:0)
        balls.withUnsafeBytes {a.setBytes($0.baseAddress!,length:256,index:1)}
        a.setBuffer(lists,offset:0,index:2)
        a.dispatchThreads(MTLSize(width:256,height:1,depth:1),threadsPerThreadgroup:MTLSize(width:256,height:1,depth:1))
        a.endEncoding()
    }
    let c=cb.makeComputeCommandEncoder()!
    c.setTexture(grid,index:0)
    c.setBytes(&eye,length:16,index:0)
    if cpu || gpu || current=="T" {
        c.setComputePipelineState(current=="T" ? dense:sparse)
        if cpu || gpu {c.setBuffer(lists,offset:0,index:2)}
        c.dispatchThreads(MTLSize(width:cpu ? 2145+Int(ptr[0]):4290,height:1,depth:1),threadsPerThreadgroup:group)
    } else {
        c.setComputePipelineState(current=="Z" ? masked:scaledPipe)
        if current=="Z" {balls.withUnsafeBytes{c.setBytes($0.baseAddress!,length:256,index:1)}}
        c.dispatchThreads(full,threadsPerThreadgroup:square)
    }
    c.endEncoding()
