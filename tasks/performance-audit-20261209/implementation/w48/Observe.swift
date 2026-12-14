import SceneKit
import Foundation
let node=SCNNode()
let group=SCNNode()
group.addChildNode(node)
var counts=[String:Int]()
func count(_ k:String){counts[k,default:0] += 1}
var obs=[
    node.observe(\.orientation,options:[]){ _,_ in count("orientation") },
    node.observe(\.transform,options:[]){ _,_ in count("transform") },
    node.observe(\.position,options:[]){ _,_ in count("position") },
    node.observe(\.isHidden,options:[]){ _,_ in count("hidden") },
    group.observe(\.childNodes,options:[]){ _,_ in count("childNodes") }
]
for i in 0...6{
    counts=[:]
    switch i {
    case 0: node.simdOrientation=simd_quatf(angle:0.7,axis:SIMD3<Float>(0,1,0))
    case 1: node.simdPosition=SIMD3<Float>(0,0,1)
    case 2: node.orientation=SCNVector4(0,0,1,0)
    case 3: node.position=SCNVector3(2,0,0)
    case 4: node.isHidden=true
    case 5: node.removeFromParentNode()
    default: group.addChildNode(node)
    }
    SCNTransaction.flush()
    print(i,counts)
}
withExtendedLifetime(obs){}
