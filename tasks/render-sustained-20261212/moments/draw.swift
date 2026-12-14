let map=grids[current]
if let grid=map, current != "readOnly" || !builtReadOnly {
    var eye=camera[1].columns.3
    eye.w=current=="N" ? -1:1
    let c=cb.makeComputeCommandEncoder()!
    c.setComputePipelineState(buildPipe)
    c.setTexture(grid,index:0)
    c.setBytes(&eye,length:16,index:0)
    // N only reads the 64-direction coefficients. Generate just that layer.
    let onlyNear=current=="N"
    let threads=MTLSize(width:grid.width,height:grid.height,depth:onlyNear ? 1:2)
    let tg=MTLSize(width:8,height:8,depth:1)
    c.dispatchThreads(threads,threadsPerThreadgroup:tg)
    c.endEncoding()
    if current=="readOnly" {builtReadOnly=true}
}
