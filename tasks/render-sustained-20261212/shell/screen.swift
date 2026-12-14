let wood=try String(contentsOf:output.appendingPathComponent("wood.surface"),encoding:.utf8)
scene.table.enumerateChildNodes { n,_ in
    for m in n.geometry?.materials ?? [] where m.name=="MG_Gold" {
        m.metalness.contents=Float(0);m.roughness.contents=Float(0.68);m.specular.contents=Float(0.25)
        m.lightingModel = .constant
        m.diffuse.contents=NSColor(srgbRed:0.34,green:0.22,blue:0.14,alpha:1)
        m.shaderModifiers=[.surface:wood]
        m.isDoubleSided=false;m.cullMode = .back
    }
}
node.renderingOrder = -1
let base=try variant("W30","base")
configure(scene)
install(scene,base)
_=state(scene,0)
let target=try Target(scene.renderer,width,height)
let probe=SCNNode()
probe.simdPosition=SIMD3(2.1,0.50,2.1);probe.simdLook(at:SIMD3(0,0.4,0))
let views=[cameraWorld,probe.simdTransform,simd_mul(simd_float4x4(simd_quatf(angle:0.3,axis:SIMD3(0,1,0))),cameraWorld)]
func show(_ g:SCNGeometry,_ pose:Int,_ hide:Bool=false) {
    SCNTransaction.begin();SCNTransaction.disableActions=true
    scene.eye.simdTransform=views[pose]
    node.geometry=g;node.isHidden=hide
    SCNTransaction.commit();SCNTransaction.flush()
}
func shot(_ g:SCNGeometry,_ pose:Int,_ hide:Bool=false)throws->Data {
    show(g,pose,hide)
    _=try target.batch(4)
    return try target.read()
}
var report=[[String:Any]](),visible=false,okay=true
for k in views.indices {
    let a=try shot(original,k), aa=try shot(original,k)
    let remove=try shot(original,k,true)
    let b=try shot(replacement,k), restored=try shot(original,k)
    let diff=difference(a,b),hit=difference(a,remove)
    try need(aa==a && a==restored && counts(a)["magenta"]==0,"control failed")
    if a != b {okay=false;try target.save(b,"candidate-\(k)")}
    visible = visible || hit["changedPixels"]!>100
    if k<2 {try target.save(a,"original-\(k)")}
    report.append(["pose":k,"a":sha(a),"aa":sha(aa),"b":sha(b),"restore":sha(restored),"changed":diff,"hidden":hit])
    try write(report,"checks.json")
    print(k,hit,diff)
}
if visible && okay {
    for k in [0,1] {
        var rows=[[String:Any]]()
        for j in 0..<9 {
            let noise=[0,4,8].contains(j)
            for arm in ([2,4,5,7].contains(j) ? [1,0]:[0,1]) {
                show(arm==1 && !noise ? replacement:original,k)
                let warm=try target.batch(4)
                let frames=try target.batch(12)
                let tail=sha(try target.read())
                try need(tail==(report[k]["a"] as! String),"tail")
                rows.append(["pair":j,"arm":arm,"noise":noise,"warm":warm.map{$0.gpu},"ms":frames.map{$0.gpu},
                    "wall":frames.map{$0.syncWall},"thermal":ProcessInfo.processInfo.thermalState.rawValue,"tail":tail])
            }
            try write(rows,"time-\(k).json")
        }
    }
}
