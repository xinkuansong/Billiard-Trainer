let work = URL(fileURLWithPath:CommandLine.arguments[5])
let field = URL(fileURLWithPath:CommandLine.arguments[6])
let resources = URL(fileURLWithPath:"CuePhys/Resources")
func load(_ url:URL, _ fmt:MTLPixelFormat, _ w:Int, _ h:Int, _ d:Int, _ offset:Int=0) throws -> MTLTexture {
    let data = try Data(contentsOf:url)
    let bytes = fmt == .r32Float ? 4 : fmt == .rgba16Unorm ? 8 : 16
    let size = w*h*d*bytes
    precondition(data.count>=size*(offset+1))
    let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:fmt,width:w,height:h,mipmapped:false)
    if d>1 {desc.textureType = .type3D; desc.depth=d}
    desc.storageMode = .shared
    desc.usage = .shaderRead
    let tex = try unwrap(device.makeTexture(descriptor:desc),"Texture allocation")
    data.withUnsafeBytes {
        tex.replace(region:MTLRegionMake3D(0,0,0,w,h,d),mipmapLevel:0,slice:0,
                    withBytes:$0.baseAddress!.advanced(by:offset*size),bytesPerRow:w*bytes,bytesPerImage:w*h*bytes)
    }
    return tex
}
let diffuse = resources.appendingPathComponent("StaticClothIrradiance-v1.bin")
let ltc = resources.appendingPathComponent("ClothSpecularLTC-v1.bin")
let maps:[String:MTLTexture] = try [
    "fixedField":load(field.appendingPathComponent("field.bin"),.rgba16Unorm,64,32,16),
    "temporalField0":load(diffuse,.rgba32Float,64,32,16),
    "temporalField1":load(diffuse,.rgba32Float,64,32,16,1),
    "h18Table0":load(ltc,.rgba32Float,48,64,1),
    "h18Table1":load(ltc,.rgba32Float,48,64,1,1),
    "bedRailVisibility":load(resources.appendingPathComponent("MobileRailDirectVisibility-v1.bin"),.r32Float,1024,512,1)
]
var records = [[String:Any]]()
for route in ["W29","B3"] {
    let base = try String(contentsOf:work.appendingPathComponent(route+".surface"),encoding:.utf8)
    let proposal = try String(contentsOf:field.appendingPathComponent(route+".surface"),encoding:.utf8)
    for pose in ["single-low","single-near","scatter-overview"] {
        try autoreleasepool {
            let scene = try makeScene(package)
            let target = try Target(scene.renderer,maxWidth,maxWidth*4/7)
            for m in scene.mats {
                for (name,tex) in maps where base.contains(name) || proposal.contains(name) {
                    m.setValue(SCNMaterialProperty(contents:tex),forKey:name)
                }
            }
            var comparisons = [[String:Any]](), timings = [[String:Any]]()
            var first = Data(), valid = true, changed = 0
            for index in [0,3,5] {
                _ = input(scene,pose,index)
                install(scene,base)
                _ = try target.batch(3)
                let a = try target.read()
                _ = try target.frame()
                let aa = try target.read()
                install(scene,proposal)
                _ = try target.batch(3)
                let b = try target.read()
                let noise = difference(a,aa), delta = difference(a,b)
                valid = valid && noise["changedPixels"]==0 && delta["maximumChannelDifference"]! <= 1
                changed += delta["changedPixels"]!
                if index==0 {
                    first = a
                    try target.save(a,route+"-"+pose+"-a")
                    try target.save(b,route+"-"+pose+"-b")
                }
                let motion = difference(first,a)["changedPixels"]!
                if index>0 && motion==0 {valid=false}
                comparisons.append(["frame":index,"noise":noise,"delta":delta,"ballControl":motion])
            }
            // Verify the candidate surface really sees the new texture, independent of tiny A/B changes.
            let marker = proposal+"\nif(temporalFieldEligible(p,n) && fixedField.get_width()==64) _surface.emission.rgb=float3(1,0,0);"
            install(scene,marker)
            _ = try target.batch(3)
            let response = counts(try target.read())
            valid = valid && response["red"]!>1000 && changed>0
            if valid {
                for pair in 0..<8 {
                    let noise = pair==0 || pair==7
                    for arm in (pair%2==0 ? [0,1] : [1,0]) {
                        install(scene,noise || arm==0 ? base : proposal)
                        _ = try target.batch(3)
                        var times = [Double]()
                        for step in 0..<6 {
                            _ = input(scene,pose,step)
                            times.append(try target.frame().gpu)
                        }
                        timings.append(["pair":pair,"arm":arm,"noise":noise,"ms":times])
                    }
                }
            }
            print(route,pose,valid,changed,response)
            records.append(["gpu":device.name,"route":route,"pose":pose,"control":response,
                            "comparisons":comparisons,"timings":timings,"valid":valid])
            try write(records,"scene.json")
        }
    }
}
