final class Grid16 {
    let pipeline:[MTLComputePipelineState]
    let tables:[MTLBuffer]
    let points=device.makeBuffer(length:561*80,options:.storageModePrivate)!
    let temp=device.makeBuffer(length:97*17*80,options:.storageModePrivate)!
    let result=device.makeBuffer(length:4753*80,options:.storageModePrivate)!
    let texture:MTLTexture
    init() throws {
        let options=MTLCompileOptions()
        if #available(macOS 15.0,*) {options.mathMode = .fast}
        let lib=try device.makeLibrary(source:String(contentsOf:output.appendingPathComponent("field.metal"),encoding:.utf8),options:options)
        pipeline=try ["anchor16","horiz97","vert97","balance97"].map{try device.makeComputePipelineState(function:lib.makeFunction(name:$0)!)}
        tables=try ["coeff","quarter","columns","bounds"].map { key in
            let data=try Data(contentsOf:output.appendingPathComponent(key+".bin"))
            return data.withUnsafeBytes{device.makeBuffer(bytes:$0.baseAddress!,length:data.count,options:.storageModeShared)!}
        }
        let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba32Float,width:97,height:245,mipmapped:false)
        desc.usage=[.shaderRead,.shaderWrite]
        desc.storageMode = .private
        texture=device.makeTexture(descriptor:desc)!
    }
    func encode(_ cmd:MTLCommandBuffer,_ pos:SIMD3<Float>,_ mirror:Bool) {
        let w=min(1,max(0,(1.18-pos.y)/0.23))
        var eye=SIMD4<Float>(pos,w*w*(3-2*w))
        var flag:UInt32=mirror ? 1:0
        func stage(_ k:Int,_ args:[MTLBuffer],_ count:Int){
            let e=cmd.makeComputeCommandEncoder()!
            e.setComputePipelineState(pipeline[k])
            for (j,b) in args.enumerated(){e.setBuffer(b,offset:0,index:j)}
            if k==3 {e.setTexture(texture,index:0)}
            else {e.setBytes(&eye,length:16,index:args.count)}
            let group=MTLSize(width:128,height:1,depth:1),span=MTLSize(width:count,height:1,depth:1)
            if k==0 {
                e.setBytes(&flag,length:4,index:5)
                e.dispatchThreadgroups(span,threadsPerThreadgroup:group)
            }else{e.dispatchThreads(span,threadsPerThreadgroup:group)}
            e.endEncoding()
        }
        stage(0,[tables[mirror ? 1:0],tables[2],tables[3],points],561)
        stage(1,[points,temp],97*17*5)
        stage(2,[temp,result],4753)
        stage(3,[result],4753)
    }
}
