let buildLib=try d.makeLibrary(source:String(contentsOf:ev.appendingPathComponent("build.metal"),encoding:.utf8),options:nil)
let buildPipe=try d.makeComputePipelineState(function:buildLib.makeFunction(name:"coefficients")!)
var grids=[String:MTLTexture]()
for name in ["Q","R","H","N","readOnly","wide"] {
    let n=name=="H" ? 64:32
    let td=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Float,width:n*2+1,height:n+1,mipmapped:false)
    td.textureType = .type2DArray
    td.arrayLength=6
    td.storageMode = .private
    td.usage=[.shaderRead,.shaderWrite]
    grids[name]=d.makeTexture(descriptor:td)!
}
