
import Metal
import QuartzCore

// The simulator SDK has no presentedTime or addPresentedHandler.
// Record the frame targets only, never substitute their timestamps for actual presentation.
enum TailObservation {
    final class Target {
        weak var node: SCNNode?
        let generation: Double
        let count: Int
        init(_ nodes:[SCNNode],_ gen:Double) {
            node = nodes.first(where: { !$0.isHidden && $0.geometry != nil }) ?? nodes.first
            generation=gen
            count=nodes.count
        }
    }
    private static let guardLock = NSLock()
    private static var targets = [UInt:Target]()
    static func track(_ scene:SCNScene,_ nodes:[SCNNode],_ gen:Double) {
        let id = D24.id(scene)
        let value = Target(nodes,gen)
        guardLock.lock()
        targets[id]=value
        guardLock.unlock()
        D24.mark("attached",gen,Double(nodes.count),Double(value.node.map{D24.id($0)} ?? 0),source:id)
    }
    static func sample(_ renderer: SCNSceneRenderer,_ scene: SCNScene,_ time:TimeInterval,_ phase:String) {
        let id=D24.id(scene)
        guardLock.lock()
        let target=targets[id]
        guardLock.unlock()
        if let t=target, let node=t.node {
            var n:SCNNode?=node
            var visible=true
            while let current=n, current !== scene.rootNode {
                if current.isHidden || current.opacity<=0 { visible=false }
                n=current.parent
            }
            D24.mark(phase+"Node",time,t.generation,(n===scene.rootNode && visible) ? Double(D24.id(node)) : 0,source:id)
        }
        let pass:MTLRenderPassDescriptor? = renderer.currentRenderPassDescriptor
        let color = pass?.colorAttachments[0]
        let tex = color?.texture.map{Double(D24.id($0 as AnyObject))} ?? 0
        let resolve = color?.resolveTexture.map{Double(D24.id($0 as AnyObject))} ?? 0
        D24.mark(phase+"Target",time,tex,resolve,source:id)
    }
}
