func expand(_ g:SCNGeometry) throws -> [Data] {
    try need(g.elements.count==1 && g.sources.count==3 && g.materials.count==1 &&
             g.materials.first?.name=="MG_Gold","noncanonical shell")
    let e=g.elements[0], n=e.primitiveCount*3, c=e.indicesChannelCount
    try need(e.primitiveType == .triangles && n==48429 && e.bytesPerIndex==4 && e.data.count==4*n*c && c>0,"element mismatch")
    let idx=e.data.withUnsafeBytes {Array($0.bindMemory(to:UInt32.self))}
    return try [SCNGeometrySource.Semantic.vertex,.normal,.texcoord].map {semantic in
        let j=try unwrap(g.sources.firstIndex{$0.semantic==semantic},"source")
        let s=g.sources[j], channel=g.geometrySourceChannels?[j].intValue ?? 0
        let bytes=s.data, w=s.componentsPerVector*s.bytesPerComponent
        try need(channel<c && channel>=0 && s.usesFloatComponents && s.bytesPerComponent==4 &&
                 w==(semantic == .texcoord ? 8:12) && s.dataStride>=w,"format")
        var out=Data(capacity:n*w)
        try bytes.withUnsafeBytes { (ptr:UnsafeRawBufferPointer) in
            for i in 0..<n {
                let k=Int(idx[e.hasInterleavedIndicesChannels ? i*c+channel:channel*n+i])
                let start=s.dataOffset+k*s.dataStride
                try need(k<s.vectorCount && start>=0 && start+w<=ptr.count,"index")
                out.append(contentsOf:ptr[start..<(start+w)])
            }
        }
        return out
    }
}
let scene=try makeScene(package)
let node=try unwrap(scene.table.childNode(withName:"Plane_007",recursively:true),"shell")
let original=try unwrap(node.geometry,"original")
let originalStreams=try expand(original)
let startBuild=CACurrentMediaTime()
var seen=[Data:UInt32](),elements=[UInt32](),packed=[Data(),Data(),Data()]
let widths=[12,12,8]
for i in 0..<48429 {
    var key=Data(capacity:32)
    for (j,w) in widths.enumerated() {key.append(originalStreams[j][(i*w)..<(i*w+w)])}
    if let prior=seen[key] {elements.append(prior);continue}
    let idx=UInt32(seen.count)
    seen[key]=idx; elements.append(idx)
    for (j,w) in widths.enumerated() {packed[j].append(originalStreams[j][(i*w)..<(i*w+w)])}
}
let sources=[SCNGeometrySource.Semantic.vertex,.normal,.texcoord].enumerated().map {j,s in
    SCNGeometrySource(data:packed[j],semantic:s,vectorCount:seen.count,usesFloatComponents:true,
        componentsPerVector:widths[j]/4,bytesPerComponent:4,dataOffset:0,dataStride:widths[j])
}
let replacement=SCNGeometry(sources:sources,elements:[SCNGeometryElement(indices:elements,primitiveType:.triangles)])
replacement.materials=original.materials
let cost=(CACurrentMediaTime()-startBuild)*1000
let verified=try expand(replacement)
let mesh:[String:Any]=["original":originalStreams.map(sha),"after":verified.map(sha),
     "channels":original.elements[0].indicesChannelCount,"sourceCounts":original.sources.map{$0.vectorCount},
     "unique":seen.count,"count":elements.count,"partialBuildMs":cost,"indices":sha(elements.withUnsafeBytes{Data($0)})]
try write(mesh,"mesh.json")
try need(verified==originalStreams && seen.count<elements.count && node.skinner==nil && node.morpher==nil,"mesh mismatch")
print("expanded",mesh)
