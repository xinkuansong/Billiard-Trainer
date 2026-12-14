let depthSource="""
#include <metal_stdlib>
using namespace metal;
vertex float4 silhouette(uint i [[vertex_id]],device const packed_float3* pos [[buffer(0)]],constant float4x4* live [[buffer(5)]]) {
    return live[2]*(live[1]*float4(float3(pos[i]),1));
}
fragment float4 flat() {return float4(0,0,0,1);}
"""
let depthLib=try d.makeLibrary(source:depthSource,options:nil)
let dp=MTLRenderPipelineDescriptor()
dp.vertexFunction=depthLib.makeFunction(name:"silhouette");dp.fragmentFunction=depthLib.makeFunction(name:"flat")
dp.colorAttachments[0].pixelFormat = .rgba16Float;dp.depthAttachmentPixelFormat = .depth32Float_stencil8;dp.rasterSampleCount=4
let blockers=try d.makeRenderPipelineState(descriptor:dp)
func geom(_ k:Int)throws->MTLBuffer {
    let data=try read("proxy-"+String(k))
    return data.withUnsafeBytes {d.makeBuffer(bytes:$0.baseAddress!,length:data.count,options:.storageModeShared)!}
}
let locations=try geom(400)
let indices=try [405,407,408,409,410,411,406].map{($0,try geom($0))}
