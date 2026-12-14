// Only allocate texture layouts. No draws, scene encoding, CPU upload or device.
import Foundation
import Metal
let device=MTLCreateSystemDefaultDevice()!
let ev=URL(fileURLWithPath:ProcessInfo.processInfo.environment["QIUJI_TEST_EVIDENCE"]!)
var rows=[[String:Any]]()
func measure(_ x:Int,_ y:Int,_ z:Int,_ tiled:Bool) {
    autoreleasepool {
        let t=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Float,width:x*33,height:y*17,mipmapped:false)
        if tiled { t.textureType = .type3D; t.depth=z*17 }
        t.storageMode = .shared
        t.usage = .shaderRead
        let bytes=device.currentAllocatedSize
        let tex=device.makeTexture(descriptor:t)!
        let delta=device.currentAllocatedSize-bytes
        rows.append(["w":tex.width,"h":tex.height,"d":tex.depth,"blocks":[x,y,z],
                     "logical":tex.width*tex.height*tex.depth*8,"allocated":tex.allocatedSize,
                     "delta":delta,"device":device.name])
    }
}
for x in 1...18 {
    for y in 1...(18/x) where 18%(x*y)==0 {
        measure(x,y,18/(x*y),true)
    }
}
measure(9,34,1,false)
measure(32,34,1,false)
let out=try JSONSerialization.data(withJSONObject:rows,options:[.prettyPrinted,.sortedKeys])
try out.write(to:ev.appendingPathComponent("layouts.json"))
try FileManager.default.copyItem(at:URL(fileURLWithPath:CommandLine.arguments[1]),to:ev.appendingPathComponent("packing.swift"))
