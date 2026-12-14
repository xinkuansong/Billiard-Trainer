final class Transforms:NSObject,SCNNodeRendererDelegate {
    var matrices=[simd_float4x4]()
    func renderNode(_ node:SCNNode,renderer:SCNRenderer,arguments args:[String:Any]){
        matrices=[SCNModelTransform,SCNModelViewTransform,SCNProjectionTransform,SCNModelViewProjectionTransform,SCNViewTransform].map {
            simd_float4x4((args[$0] as! NSValue).scnMatrix4Value)
        }
    }
}
