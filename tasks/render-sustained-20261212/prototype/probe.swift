import CryptoKit
import Foundation
import MetalKit

// Only the current, unmodified StaticClothRailReuse enum is appended by run.py.
let paths = CommandLine.arguments
let folder = URL(fileURLWithPath: paths[1])
let res = URL(fileURLWithPath: "CuePhys/Resources")
func source(_ file: String) throws -> String {
    try String(contentsOf: URL(fileURLWithPath: file), encoding: .utf8)
}
let phone = try source(paths[2])
let b3 = try source(paths[3])
precondition(StaticClothRailReuse.replacing(in: phone) == b3)
precondition(StaticClothRailReuse.restoring(in: b3) == phone)
precondition(StaticClothRailReuse.restoring(in: try! source(folder.appendingPathComponent("combined.surface").path)) == nil)

guard let gpu = MTLCreateSystemDefaultDevice(), let queue = gpu.makeCommandQueue() else {
    fatalError("Metal device unavailable")
}
print(gpu.name)
func texture(_ file: URL, _ w: Int, _ h: Int, _ d: Int, _ format: MTLPixelFormat, _ index: Int = 0) throws -> MTLTexture {
    let data = try Data(contentsOf: file)
    let row = w * (format == .r32Float ? 4 : format == .rgba16Float ? 8 : 16)
    let size = row * h * d
    precondition(data.count >= (index+1) * size)
    let desc = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: w, height: h, mipmapped: false)
    if d > 1 { desc.textureType = .type3D; desc.depth = d }
    desc.storageMode = .shared
    desc.usage = .shaderRead
    let tex = gpu.makeTexture(descriptor: desc)!
    data.withUnsafeBytes { raw in
        tex.replace(region: MTLRegionMake3D(0,0,0,w,h,d), mipmapLevel: 0, slice: 0,
                    withBytes: raw.baseAddress!.advanced(by: size * index), bytesPerRow: row, bytesPerImage: row*h)
    }
    return tex
}
let ltc = res.appendingPathComponent("ClothSpecularLTC-v1.bin")
let field = res.appendingPathComponent("StaticClothIrradiance-v1.bin")
let textures = try [
    texture(ltc,48,64,1,.rgba32Float), texture(ltc,48,64,1,.rgba32Float,1),
    texture(field,64,32,16,.rgba32Float), texture(field,64,32,16,.rgba32Float,1),
    MTKTextureLoader(device: gpu).newTexture(URL: res.appendingPathComponent("MobileRailOcclusion.png"),
        options: [.SRGB:false, .origin:MTKTextureLoader.Origin.topLeft]),
    texture(res.appendingPathComponent("MobileRailDirectVisibility-v1.bin"),1024,512,1,.r32Float),
    texture(URL(fileURLWithPath: paths[4]),272,315,1,.rgba16Float)
]
let data = try Data(contentsOf: folder.appendingPathComponent("points.bin"))
let count = data.count / (16 * 21)
let input = data.withUnsafeBytes { gpu.makeBuffer(bytes:$0.baseAddress!, length:$0.count, options:.storageModeShared)! }
let output = gpu.makeBuffer(length:count*32,options:.storageModeShared)!
for variant in ["b3", "s1b", "combined"] {
    do {
        let shader = try source(folder.appendingPathComponent(variant+".metal").path)
        let library = try gpu.makeLibrary(source: shader, options: nil)
        let pipeline = try gpu.makeComputePipelineState(function:library.makeFunction(name:"probe")!)
        let buffer = queue.makeCommandBuffer()!
        let encoder = buffer.makeComputeCommandEncoder()!
        encoder.setComputePipelineState(pipeline)
        encoder.setBuffer(input,offset:0,index:0)
        encoder.setBuffer(output,offset:0,index:1)
        for (i,t) in textures.enumerated() { encoder.setTexture(t,index:i) }
        encoder.dispatchThreads(MTLSize(width:count,height:1,depth:1),
                                threadsPerThreadgroup:MTLSize(width:pipeline.threadExecutionWidth,height:1,depth:1))
        encoder.endEncoding()
        buffer.commit()
        buffer.waitUntilCompleted()
        if let error = buffer.error { throw error }
        try Data(bytes:output.contents(),count:output.length).write(to:folder.appendingPathComponent(variant+".bin"))
    } catch {
        FileHandle.standardError.write(Data((variant + error.localizedDescription).utf8))
        exit(1)
    }
}
