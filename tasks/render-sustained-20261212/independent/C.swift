import Foundation
import Metal
import simd
let ev=URL(fileURLWithPath:CommandLine.arguments[1]),work=URL(fileURLWithPath:CommandLine.arguments[2])
func read(_ name:String)throws->Data {try Data(contentsOf:work.appendingPathComponent(name))}
let d=MTLCreateSystemDefaultDevice()!,q=d.makeCommandQueue()!
let lib=try d.makeLibrary(source:String(contentsOf:ev.appendingPathComponent("forward.metal"),encoding:.utf8),options:nil)
let w=2360,h=1640
func target(_ color:Bool,_ samples:Int)->MTLTexture {
 let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:color ? .rgba16Float:.depth32Float,width:w,height:h,mipmapped:false)
 desc.usage=[.renderTarget]
 if samples>1 {desc.storageMode = .private;desc.textureType = .type2DMultisample;desc.sampleCount=samples}
 else {desc.storageMode = .shared}
 return d.makeTexture(descriptor:desc)!
}
let pd=MTLRenderPipelineDescriptor()
pd.vertexFunction=lib.makeFunction(name:"bed");pd.fragmentFunction=lib.makeFunction(name:"cloth")
pd.colorAttachments[0].pixelFormat = .rgba16Float;pd.depthAttachmentPixelFormat = .depth32Float;pd.rasterSampleCount=4
let pipe=try d.makeRenderPipelineState(descriptor:pd)
let dd=MTLDepthStencilDescriptor();dd.depthCompareFunction = .greaterEqual;dd.isDepthWriteEnabled=true
let ds=d.makeDepthStencilState(descriptor:dd)!
let frame=MTLRenderPassDescriptor(),dst=target(true,1)
let a=frame.colorAttachments[0]!
a.texture=target(true,4);a.resolveTexture=dst;a.loadAction = .clear;a.clearColor=MTLClearColorMake(0,0,0,0);a.storeAction = .multisampleResolve
frame.depthAttachment.texture=target(false,4);frame.depthAttachment.clearDepth=0;frame.depthAttachment.loadAction = .clear;frame.depthAttachment.storeAction = .dontCare
let buffers=try (400...404).map{ k -> MTLBuffer in
 let data=try read(String(k))
 return data.withUnsafeBytes {d.makeBuffer(bytes:$0.baseAddress!,length:data.count,options:.storageModeShared)!}
}
let textures=try [142,139,136].map{ k -> MTLTexture in
 let ao=k==136
 let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:ao ? .rgba8Unorm_srgb:.rgba8Unorm,width:ao ? 128:2048,height:ao ? 64:2048,mipmapped:!ao)
 desc.usage = .shaderRead; desc.storageMode = .shared
 let tex=d.makeTexture(descriptor:desc)!
 for j in 0..<tex.mipmapLevelCount {
    let x=tex.width>>j,y=tex.height>>j
    let data=try read("\(k)-\(j)")
    precondition(data.count==4*x*y)
    data.withUnsafeBytes{tex.replace(region:MTLRegionMake2D(0,0,x,y),mipmapLevel:j,withBytes:$0.baseAddress!,bytesPerRow:x*4)}
 }
 return tex
}
let raw=try read("camera"), balls=try read("balls")
for (j,key) in ["base","flat","rough","off","roll","yaw","restore"].enumerated(){
 var camera=raw.withUnsafeBytes{Array($0.bindMemory(to:simd_float4x4.self))}
 var cue=balls.withUnsafeBytes{Array($0.bindMemory(to:SIMD4<Float>.self))}
 var mode=UInt32(j)
 if key=="off" {cue=Array(repeating:.zero,count:16)}
 if key=="roll" {cue[0].x+=0.018}
 if key=="yaw" {
    camera[1]=simd_float4x4(simd_quatf(angle:0.025,axis:SIMD3<Float>(0,1,0)))*camera[1]
    camera[0]=camera[1].inverse;camera[3]=camera[2]*camera[0];camera[5]=camera[0]*camera[4]
 }
 let cb=q.makeCommandBuffer()!, e=cb.makeRenderCommandEncoder(descriptor:frame)!
 e.setRenderPipelineState(pipe);e.setDepthStencilState(ds);e.setCullMode(.none)
 for i in 0..<4 {e.setVertexBuffer(buffers[i],offset:0,index:i)}
 for (i,t) in textures.enumerated(){e.setFragmentTexture(t,index:i)}
 camera.withUnsafeBytes{e.setVertexBytes($0.baseAddress!,length:384,index:4);e.setFragmentBytes($0.baseAddress!,length:384,index:0)}
 cue.withUnsafeBytes{e.setFragmentBytes($0.baseAddress!,length:256,index:1)}
 e.setFragmentBytes(&mode,length:4,index:2)
 e.drawIndexedPrimitives(type:.triangle,indexCount:58830,indexType:.uint32,indexBuffer:buffers[4],indexBufferOffset:0)
 e.endEncoding();cb.commit();cb.waitUntilCompleted()
 if let err=cb.error{throw err}
 var result=Data(count:w*h*8)
 result.withUnsafeMutableBytes{dst.getBytes($0.baseAddress!,bytesPerRow:w*8,from:MTLRegionMake2D(0,0,w,h),mipmapLevel:0)}
 try result.write(to:work.appendingPathComponent(key+".rgba"))
}
print(d.name)
