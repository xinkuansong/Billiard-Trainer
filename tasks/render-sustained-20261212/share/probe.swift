import Foundation
import Metal

let work = URL(fileURLWithPath: CommandLine.arguments[1])
let ev = URL(fileURLWithPath: CommandLine.arguments[2])
let dev = MTLCreateSystemDefaultDevice()!
let queue = dev.makeCommandQueue()!
let lib = try dev.makeLibrary(source: String(contentsOf:ev.appendingPathComponent("compare.metal"), encoding:.utf8),options:nil)
let pipeline = try dev.makeComputePipelineState(function:lib.makeFunction(name:"delta")!)
let w = 2360, h = 1640
let stride = (w*4+255) & ~255
let buffers = (0..<2).map { _ in dev.makeBuffer(length:stride*h,options:.storageModePrivate)! }
let files = try JSONDecoder().decode([Int].self,from:Data(contentsOf:ev.appendingPathComponent("ids.json")))
let counts = dev.makeBuffer(length:files.count*12,options:.storageModeShared)!
memset(counts.contents(),0,counts.length)
let td = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm_srgb,width:w,height:h,mipmapped:false)
td.storageMode = .shared
td.usage = [.renderTarget,.shaderRead]
let tex = dev.makeTexture(descriptor:td)!
var rows = [[String:Any]]()
for (i,id) in files.enumerated() {
    let data = try Data(contentsOf:work.appendingPathComponent("\(id).raw"),options:.mappedIfSafe)
    precondition(data.count==w*h*4)
    data.withUnsafeBytes { tex.replace(region:MTLRegionMake2D(0,0,w,h),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:w*4) }
    let cb=queue.makeCommandBuffer()!
    let blit=cb.makeBlitCommandEncoder()!
    blit.copy(from:tex,sourceSlice:0,sourceLevel:0,sourceOrigin:MTLOrigin(x:0,y:0,z:0),
              sourceSize:MTLSize(width:w,height:h,depth:1),to:buffers[i%2],destinationOffset:0,
              destinationBytesPerRow:stride,destinationBytesPerImage:stride*h)
    blit.endEncoding()
    let continuous = i>0 && id==files[i-1]+1
    if continuous {
        let encoder=cb.makeComputeCommandEncoder()!
        encoder.setComputePipelineState(pipeline)
        for (j,buffer) in [buffers[1-i%2],buffers[i%2],counts].enumerated() {
            encoder.setBuffer(buffer,offset:0,index:j)
        }
        var dims=SIMD4<UInt32>(UInt32(w),UInt32(h),UInt32(stride/4),UInt32(i*3))
        encoder.setBytes(&dims,length:16,index:3)
        encoder.dispatchThreadgroups(MTLSize(width:(w+15)/16,height:(h+15)/16,depth:1),
                                     threadsPerThreadgroup:MTLSize(width:16,height:16,depth:1))
        encoder.endEncoding()
    }
    // Synchronous only for the standalone fixture reusing one upload texture.
    cb.commit()
    cb.waitUntilCompleted()
    precondition(cb.status == .completed)
    let c=counts.contents().assumingMemoryBound(to:UInt32.self).advanced(by:3*i)
    precondition(c[0] == (continuous ? UInt32(w*h) : 0))
    rows.append(["id":id,"compared":continuous,"pixels":Int(c[0]),"changed":Int(c[1]),"peak":Int(c[2])])
}
let record:[String:Any]=["device":dev.name,"w":w,"h":h,"stride":stride,"buffers":buffers.map{$0.allocatedSize},
                         "counters":counts.allocatedSize,"results":rows]
try JSONSerialization.data(withJSONObject:record,options:[.prettyPrinted,.sortedKeys]).write(to:ev.appendingPathComponent("delta.json"))
