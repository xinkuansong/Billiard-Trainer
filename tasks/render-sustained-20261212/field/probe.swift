import Foundation
import Metal

let args = CommandLine.arguments
let work = URL(fileURLWithPath: args[1])
let out = URL(fileURLWithPath: args[2])
let gpu = MTLCreateSystemDefaultDevice()!
precondition(gpu.supports32BitFloatFiltering, "Required for original C1 controls only")
let queue = gpu.makeCommandQueue()!
func texture(_ data: Data, bytes: Int = 16, offset: Int = 0) -> MTLTexture {
    let desc = MTLTextureDescriptor()
    desc.textureType = .type3D
    desc.width = 64
    desc.height = 32
    desc.depth = 16
    desc.pixelFormat = bytes == 16 ? .rgba32Float : .rgba16Unorm
    desc.storageMode = .shared
    desc.usage = .shaderRead
    let field = gpu.makeTexture(descriptor: desc)!
    precondition(data.count >= offset + 32768 * bytes)
    data.withUnsafeBytes {
        field.replace(region: MTLRegionMake3D(0,0,0,64,32,16), mipmapLevel: 0, slice: 0,
                      withBytes: $0.baseAddress!.advanced(by: offset), bytesPerRow: 64*bytes, bytesPerImage: 2048*bytes)
    }
    return field
}
let raw = try Data(contentsOf: URL(fileURLWithPath: args[3]))
let pair = [texture(raw), texture(raw, offset: 32768*16)]
let merged = texture(try Data(contentsOf: work.appendingPathComponent("merged.bin")))
let decoded = texture(try Data(contentsOf: work.appendingPathComponent("decoded.bin")))
let compact = texture(try Data(contentsOf: out.appendingPathComponent("field.bin")), bytes: 8)
let device: [String:Any] = ["gpu":gpu.name, "pairedBytes":pair.reduce(0){$0+$1.allocatedSize},
                            "compactBytes":compact.allocatedSize, "singleBytes":merged.allocatedSize]
try JSONSerialization.data(withJSONObject: device).write(to: out.appendingPathComponent("device.json"))
let variants: [(String,String,[MTLTexture])] = [
    ("analytic","analyticLight",[]), ("c1","pairedLight",pair),
    ("sum","singleLight",[merged]), ("decoded","singleLight",[decoded]), ("packed","compactLight",[compact])
]
let source = try String(contentsOf: out.appendingPathComponent("check.metal"), encoding: .utf8)
var samples = Data()
for path in args.dropFirst(4) { samples.append(try Data(contentsOf: URL(fileURLWithPath:path))) }
let count = samples.count/48
let input = samples.withUnsafeBytes {
    gpu.makeBuffer(bytes:$0.baseAddress!, length:samples.count, options:.storageModeShared)!
}
for fast in [false,true] {
    let opts = MTLCompileOptions()
    opts.mathMode = fast ? .fast : .safe
    let lib = try gpu.makeLibrary(source:source,options:opts)
    for (label, name, tables) in variants {
        let pipeline = try gpu.makeComputePipelineState(function:lib.makeFunction(name:name)!)
        let cmd = queue.makeCommandBuffer()!
        let enc = cmd.makeComputeCommandEncoder()!
        let output = gpu.makeBuffer(length:count*16,options:.storageModeShared)!
        enc.setComputePipelineState(pipeline)
        enc.setBuffer(input,offset:0,index:0)
        enc.setBuffer(output,offset:0,index:1)
        for (index,table) in tables.enumerated() { enc.setTexture(table,index:index) }
        enc.dispatchThreads(MTLSize(width:count,height:1,depth:1),
                            threadsPerThreadgroup:MTLSize(width:pipeline.threadExecutionWidth,height:1,depth:1))
        enc.endEncoding()
        cmd.commit()
        cmd.waitUntilCompleted()
        precondition(cmd.status == .completed)
        let file = (fast ? "fast-" : "safe-") + label + ".bin"
        try Data(bytes:output.contents(),count:output.length).write(to:out.appendingPathComponent(file))
    }
}
print(device, count)
