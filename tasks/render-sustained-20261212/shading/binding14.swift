    if ProcessInfo.processInfo.environment["BIND14"]=="packed" {
        let desc=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba8Unorm,width:2048,height:2048,mipmapped:true)
        desc.usage = .shaderRead
        desc.storageMode = .shared
        let tex=device.makeTexture(descriptor:desc)!
        for j in 0..<tex.mipmapLevelCount {
            let w=2048>>j
            let data=try Data(contentsOf:path.appendingPathComponent("144-"+String(j)))
            precondition(data.count==w*w*4)
            data.withUnsafeBytes{tex.replace(region:MTLRegionMake2D(0,0,w,w),mipmapLevel:j,withBytes:$0.baseAddress!,bytesPerRow:w*4)}
        }
        let target=m.emission
        target.contents=tex
        target.contentsTransform=m.normal.contentsTransform
        target.mappingChannel=m.normal.mappingChannel
        target.wrapS=m.normal.wrapS
        target.wrapT=m.normal.wrapT
        target.magnificationFilter=m.normal.magnificationFilter
        target.minificationFilter=m.normal.minificationFilter
        target.mipFilter=m.normal.mipFilter
        target.maxAnisotropy=m.normal.maxAnisotropy
        target.intensity=1
        m.normal.contents=nil
        m.roughness.contents=Float(0.8)
        let shader=try String(contentsOf:output.appendingPathComponent("s14-binding14.metal"),encoding:.utf8)
        var mods=m.shaderModifiers!
        let surface=mods[.surface]!
        precondition(surface.components(separatedBy:"#pragma body").count==2)
        mods[.surface]=surface.replacingOccurrences(of:"#pragma body",with:"#pragma body\n"+shader+"\n")
        m.shaderModifiers=mods
    }
