final class Sheet18 {
    let scene:SceneFixture
    let color:MTLTexture
    let depth:MTLTexture
    var renderer:SCNRenderer {scene.renderer}
    init(_ route:String) throws {
        let s=try makeScene(package)
        scene=s
        configure(s)
        let m=s.mats[0]
        for (key,texture) in maps where try variant(route,"pre").contains(key) {
            m.setValue(SCNMaterialProperty(contents:texture),forKey:key)
        }
        s.scene.rootNode.enumerateHierarchy { node,_ in
            if let geom=node.geometry {
                if !geom.materials.contains(where:{$0===m}) {node.geometry=nil}
                else {for other in geom.materials where other !== m {other.colorBufferWriteMask = []}}
            }
        }
        s.scene.background.contents=NSColor.black
        let d=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rg16Float,width:width,height:height,mipmapped:false)
        d.usage=[.renderTarget,.shaderRead];d.storageMode = .private
        color=try unwrap(device.makeTexture(descriptor:d),"sheet")
        d.pixelFormat = .depth32Float_stencil8; d.storageMode = .memoryless; d.usage = .renderTarget
        depth=try unwrap(device.makeTexture(descriptor:d),"transient depth")
        try write(["size":color.allocatedSize,"depth":depth.allocatedSize,"depthMode":depth.storageMode.rawValue,"samples":color.sampleCount],route+"-mem.json")
    }
    func scan(_ k:Int) throws {
        let stride=((width*4+255)/256)*256
        let staging=device.makeBuffer(length:stride*height,options:.storageModeShared)!
        let cb=device.makeCommandQueue()!.makeCommandBuffer()!
        let e=cb.makeBlitCommandEncoder()!
        e.copy(from:color,sourceSlice:0,sourceLevel:0,sourceOrigin:MTLOrigin(x:0,y:0,z:0),sourceSize:MTLSize(width:width,height:height,depth:1),to:staging,destinationOffset:0,destinationBytesPerRow:stride,destinationBytesPerImage:stride*height)
        e.endEncoding();cb.commit();cb.waitUntilCompleted();try done(cb)
        var near=0,far=0,other=0
        for y in 0..<height {
            let p=staging.contents().advanced(by:y*stride).assumingMemoryBound(to:SIMD2<Float16>.self)
            for x in 0..<width {
                let v=p[x]
                if v.y<0 {near+=1} else if v.y>0 {far+=1} else {other+=1}
            }
        }
        let path=CommandLine.arguments[7]+"-count"+String(k)
        try write(["near":near,"far":far,"other":other],path+".json")
        try need(near>0 && far>0 && other>0,"invalid occupancy "+path)
    }
}
