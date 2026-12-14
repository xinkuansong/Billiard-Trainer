func gather(_ texture:MTLTexture,_ dir:URL,_ name:String)throws {
    let d=texture.device
    precondition(texture.sampleCount==4 && texture.pixelFormat == .rgba16Float)
    let source="""
    #include <metal_stdlib>
    using namespace metal;
    kernel void probe(texture2d_ms<half,access::read> image [[texture(0)]],
                      device const uint2* coords [[buffer(0)]],
                      device half4* values [[buffer(1)]],uint i [[thread_position_in_grid]]){
        values[i]=image.read(coords[i/4],i%4);
    }
    """
    let lib=try d.makeLibrary(source:source,options:nil)
    let state=try d.makeComputePipelineState(function:lib.makeFunction(name:"probe")!)
    let coords=try Data(contentsOf:dir.appendingPathComponent("coords.bin"))
    let xy=coords.withUnsafeBytes{d.makeBuffer(bytes:$0.baseAddress!,length:$0.count,options:.storageModeShared)!}
    let out=d.makeBuffer(length:4*coords.count,options:.storageModeShared)!
    let q=d.makeCommandQueue()!,cb=q.makeCommandBuffer()!,e=cb.makeComputeCommandEncoder()!
    e.setComputePipelineState(state); e.setTexture(texture,index:0)
    e.setBuffer(xy,offset:0,index:0);e.setBuffer(out,offset:0,index:1)
    e.dispatchThreads(MTLSize(width:coords.count/2,height:1,depth:1),threadsPerThreadgroup:MTLSize(width:32,height:1,depth:1))
    e.endEncoding();cb.commit();cb.waitUntilCompleted()
    if let err=cb.error{throw err}
    try Data(bytes:out.contents(),count:out.length).write(to:dir.appendingPathComponent(name+".ms"))
}
