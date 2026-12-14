import Foundation
import SceneKit
import QuartzCore

final class Observer:NSObject {
    var count=0
    override func observeValue(forKeyPath path:String?, of object:Any?, change:[NSKeyValueChangeKey:Any]?,context:UnsafeMutableRawPointer?) {count+=1}
}
let nodes=(0..<35).map{ _ in SCNNode() }
let keys=[#keyPath(SCNNode.transform),#keyPath(SCNNode.isHidden),#keyPath(SCNNode.opacity),#keyPath(SCNNode.geometry),#keyPath(SCNNode.childNodes)]
let ref=Observer()
var tokens=[NSKeyValueObservation]()
func attach(_ way:Int){
    for n in nodes {
        if way==0 {
            tokens.append(n.observe(\.transform,options:[]){_,_ in ref.count+=1})
            tokens.append(n.observe(\.isHidden,options:[]){_,_ in ref.count+=1})
            tokens.append(n.observe(\.opacity,options:[]){_,_ in ref.count+=1})
            tokens.append(n.observe(\.geometry,options:[]){_,_ in ref.count+=1})
            tokens.append(n.observe(\.childNodes,options:[]){_,_ in ref.count+=1})
        } else if way==1 {
            for k in keys {n.addObserver(ref,forKeyPath:k,options:[],context:nil)}
        }
    }
}
func drop(_ way:Int){
    if way==0{tokens.removeAll()}
    if way==1{for n in nodes {for k in keys {n.removeObserver(ref,forKeyPath:k,context:nil)}}}
}
func churn(){
    for i in 0..<100{
        let n=nodes[i%nodes.count]
        n.simdPosition=SIMD3<Float>(Float(i),0,1)
        n.opacity=CGFloat(i)/100
        n.isHidden=(i%2==0)
        let child=SCNNode()
        n.addChildNode(child)
        child.removeFromParentNode()
    }
}
var data=[[[Double]]](repeating:[],count:3)
for i in 0..<18 {
    for j in 0..<3 {
        let way=(i+j)%3
        autoreleasepool {
            ref.count=0
            let t=CACurrentMediaTime()
            attach(way)
            let a=CACurrentMediaTime()
            churn()
            let b=CACurrentMediaTime()
            drop(way)
            let c=CACurrentMediaTime()
            data[way].append([(a-t)*1000,(b-a)*1000,(c-b)*1000,Double(ref.count)])
        }
    }
}
for (w,d) in data.enumerated(){
    print(["tokens","observer","none"][w],(0..<4).map{k in d.map{$0[k]}.sorted()[d.count/2]})
}
