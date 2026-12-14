import Foundation
import SceneKit
import Metal
import AppKit
import QuartzCore

// One triangle, one fragment per interior pixel. No coincident edges or multisample writes.
let dev=MTLCreateSystemDefaultDevice()!, q=dev.makeCommandQueue()!
let r=SCNRenderer(device:dev,options:nil), scene=SCNScene(), eye=SCNNode()
let cam=SCNCamera()
cam.usesOrthographicProjection=true;cam.orthographicScale=1;cam.zNear=0.01;cam.zFar=4
eye.camera=cam;eye.position=SCNVector3(0,0,1)
let g=SCNGeometry(sources:[SCNGeometrySource(vertices:[SCNVector3(-1,-1,0),SCNVector3(1,-1,0),SCNVector3(0,1,0)])],
                  elements:[SCNGeometryElement(indices:[Int32(0),1,2],primitiveType:.triangles)])
let obj=SCNNode(geometry:g), m=SCNMaterial()
m.lightingModel = .constant
m.isDoubleSided=true
g.materials=[m]
scene.rootNode.addChildNode(obj);scene.rootNode.addChildNode(eye)
r.scene=scene;r.pointOfView=eye;r.autoenablesDefaultLighting=false
func texture(_ usage:MTLTextureUsage)->MTLTexture {
    let td=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rgba16Float,width:64,height:64,mipmapped:false)
    td.usage=usage;td.storageMode = .shared
    return dev.makeTexture(descriptor:td)!
}
let output=texture(.renderTarget), tap=texture([.shaderRead,.shaderWrite])
func pull(_ t:MTLTexture)->[UInt16] {
    var data=[UInt16](repeating:0,count:64*64*4)
    data.withUnsafeMutableBytes{t.getBytes($0.baseAddress!,bytesPerRow:512,from:MTLRegionMake2D(0,0,64,64),mipmapLevel:0)}
    return data
}
let empty=[UInt16](repeating:0,count:64*64*4)
empty.withUnsafeBytes{tap.replace(region:MTLRegionMake2D(0,0,64,64),mipmapLevel:0,withBytes:$0.baseAddress!,bytesPerRow:512)}
let tag=CommandLine.arguments[1]
let body="""
#pragma body
_output.color=float4(.5f,.25f,.125f,1.f);
"""
let store="""
float4 pTap=scn_frame.projectionTransform*float4(_surface.position.xyz,1.f);
float2 xyTap=(pTap.xy/pTap.w*float2(.5f,-.5f)+.5f)*64.f;
if(all(xyTap>=float2(28.f)) && all(xyTap<float2(36.f))) {
   scratchTap.write(_output.color,uint2(xyTap));
}
"""
m.shaderModifiers=[.fragment: tag=="control" ? body : "#pragma arguments\ntexture2d<float, access::"+tag+"> scratchTap;\n"+body+"\n"+store]
if tag != "control" {m.setValue(SCNMaterialProperty(contents:tap),forKey:"scratchTap")}
SCNTransaction.flush()
let pass=MTLRenderPassDescriptor()
pass.colorAttachments[0].texture=output;pass.colorAttachments[0].loadAction = .clear;pass.colorAttachments[0].storeAction = .store
let cmd=q.makeCommandBuffer()!
let start=CACurrentMediaTime()
r.render(atTime:1,viewport:CGRect(x:0,y:0,width:64,height:64),commandBuffer:cmd,passDescriptor:pass)
let encoded=CACurrentMediaTime()
cmd.commit();cmd.waitUntilCompleted()
let frame=pull(output), data=pull(tap)
func count(_ a:[UInt16])->Int {stride(from:0,to:a.count,by:4).filter{Array(a[$0..<$0+4])==[14336,13312,12288,15360]}.count}
print("RESULT",tag,dev.name,cmd.status.rawValue,count(frame),count(data),data.filter{$0 != 0}.count,(encoded-start)*1000,(cmd.gpuEndTime-cmd.gpuStartTime)*1000)
