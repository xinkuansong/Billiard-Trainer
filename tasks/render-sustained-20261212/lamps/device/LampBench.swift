
#if DEBUG
import CryptoKit
import Metal
import Foundation

@MainActor final class LampBench {
    static let shared = LampBench()
    var started = false
    let folder = FileManager.default.urls(for:.documentDirectory,in:.userDomainMask)[0].appendingPathComponent("Lamps")
    var thermal:Int { ProcessInfo.processInfo.thermalState.rawValue }
    func save(_ name:String,_ row:[String:Any]) {
        var entry=row
        entry["thermal"]=thermal
        entry["pid"]=ProcessInfo.processInfo.processIdentifier
        entry["time"]=CACurrentMediaTime()
        do {
            try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
            try JSONSerialization.data(withJSONObject:entry,options:[.prettyPrinted,.sortedKeys])
                .write(to:folder.appendingPathComponent(name+".json"),options:.atomic)
        } catch { NSLog("Lamp report %@",String(describing:error)) }
    }
    func lights(_ scene:SCNScene)->[[String:Any]] {
        var list=[[String:Any]]()
        scene.rootNode.enumerateChildNodes { n,_ in
            if let l=n.light {
                list.append(["name":n.name ?? "", "type":l.type.rawValue,"intensity":Double(l.intensity),
                             "shadow":l.castsShadow,"hidden":n.isHidden,"size":Double(l.shadowMapSize.width)])
            }
        }
        return list
    }
    func enter(_ vm:PositionPlayViewModel) {
        guard !started else {return}
        started=true
        save("started",["os":UIDevice.current.systemVersion])
        DispatchQueue.main.asyncAfter(deadline:.now()+2.5) {
            _=vm.requestPlayerView(.thirdPerson)
            DispatchQueue.main.asyncAfter(deadline:.now()+2) { [self] in
                guard trial(vm,"third") else {return}
                _=vm.requestPlayerView(.firstPerson)
                DispatchQueue.main.asyncAfter(deadline:.now()+2) { [self] in
                    guard trial(vm,"first") else {return}
                    DispatchQueue.main.asyncAfter(deadline:.now()+1) { [self] in
                        guard thermal < 2 else {save("done",["status":"thermal"]);return}
                        let test=AngleTrainingScene()
                        test.setupScene(recipe:.liveReference)
                        save("fresh",["lights":lights(test)])
                        MobileReferenceLighting.apply(to:test)
                        save("reapply",["lights":lights(test)])
                        test.setupScene(recipe:.liveReference)
                        save("rebuild",["lights":lights(test)])
                        save("done",["status":"complete"])
                    }
                }
            }
        }
    }
    func trial(_ vm:PositionPlayViewModel,_ label:String)->Bool {
        let scene=vm.scene
        save(label+"-start",["lights":lights(scene),"recipe":scene.declaredRenderRecipe?.rawValue ?? "nil",
             "balls":scene.allBallNodes.count,"profile":scene.renderingProfile.rawValue,
             "source":materials(scene).map{digest($0.shaderModifiers?[.surface] ?? "")}])
        guard thermal < 2, let view=scene.closeupViewport, let rig=scene.cameraRig,
              (label=="third" && rig.playerView == .thirdPerson) || (label=="first" && rig.playerView == .firstPerson)
        else {save("done",["status":"camera, view or thermal","label":label]);return false}
        do {try benchmark(scene,view:view,label:label); return true}
        catch {save("done",["status":String(describing:error),"label":label]);return false}
    }
    func materials(_ scene:AngleTrainingScene)->[SCNMaterial] {
        var result=[SCNMaterial]()
        scene.tableNode?.enumerateChildNodes { n,_ in
            for m in n.geometry?.materials ?? [] where m.name=="TaiNi" {
                if !result.contains(where:{$0===m}) {result.append(m)}
            }
        }
        return result
    }
    func digest(_ s:String)->String {SHA256.hash(data:Data(s.utf8)).map{String(format:"%02x",$0)}.joined()}
    @MainActor func benchmark(_ scene:AngleTrainingScene,view:SCNView,label:String) throws {
        func problem(_ name:String)->NSError { NSError(domain:name,code:1) }
        let mats=materials(scene)
        guard !mats.isEmpty, let device=view.device,let q=device.makeCommandQueue(),let cam=scene.cameraNode,
              view.antialiasingMode == .multisampling4X else {throw problem("target")}
        let w=Int((view.bounds.width*view.contentScaleFactor).rounded()), h=Int((view.bounds.height*view.contentScaleFactor).rounded())
        let r=SCNRenderer(device:device,options:nil)
        r.scene=scene;r.pointOfView=cam;r.delegate=scene.contactOcclusion;r.autoenablesDefaultLighting=false;r.isPlaying=false
        let td=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:view.colorPixelFormat,width:w,height:h,mipmapped:false)
        td.storageMode = .private;td.usage=[.renderTarget,.shaderRead]
        guard let dest=device.makeTexture(descriptor:td) else {throw problem("resolve")}
        td.textureType = .type2DMultisample; td.sampleCount=4
        guard let ms=device.makeTexture(descriptor:td) else {throw problem("multisample")}
        td.pixelFormat = .depth32Float_stencil8;td.usage = .renderTarget
        guard let depth=device.makeTexture(descriptor:td) else {throw problem("depth")}
        let before=cam.simdTransform
        func draw() throws ->Double {
            let pass=MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture=ms;pass.colorAttachments[0].resolveTexture=dest
            pass.colorAttachments[0].loadAction = .clear;pass.colorAttachments[0].storeAction = .multisampleResolve
            pass.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,1)
            pass.depthAttachment.texture=depth;pass.depthAttachment.loadAction = .clear;pass.depthAttachment.storeAction = .dontCare
            pass.stencilAttachment.texture=depth;pass.stencilAttachment.loadAction = .clear;pass.stencilAttachment.storeAction = .dontCare
            guard let cmd=q.makeCommandBuffer() else {throw problem("command")}
            r.render(atTime:1,viewport:CGRect(x:0,y:0,width:w,height:h),commandBuffer:cmd,passDescriptor:pass)
            cmd.commit();cmd.waitUntilCompleted()
            let elapsed=(cmd.gpuEndTime-cmd.gpuStartTime)*1000
            guard cmd.status == .completed,cmd.gpuStartTime>0,elapsed>0 else {throw problem("GPU timing")}
            return elapsed
        }
        func pixels() throws ->Data {
            let stride=((w*4+255)/256)*256
            guard dest.pixelFormat == .bgra8Unorm_srgb || dest.pixelFormat == .bgra8Unorm,
                  let buffer=device.makeBuffer(length:stride*h,options:.storageModeShared),
                  let cmd=q.makeCommandBuffer(),let blit=cmd.makeBlitCommandEncoder() else {throw problem("readback")}
            memset(buffer.contents(),0,stride*h)
            blit.copy(from:dest,sourceSlice:0,sourceLevel:0,sourceOrigin:MTLOrigin(x:0,y:0,z:0),sourceSize:MTLSize(width:w,height:h,depth:1),to:buffer,destinationOffset:0,destinationBytesPerRow:stride,destinationBytesPerImage:stride*h)
            blit.endEncoding();cmd.commit();cmd.waitUntilCompleted()
            guard cmd.status == .completed else {throw problem("readback result")}
            var data=Data(capacity:w*h*4)
            for y in 0..<h {data.append(buffer.contents().advanced(by:y*stride).assumingMemoryBound(to:UInt8.self),count:w*4)}
            return data
        }
        let old=scene.lampSources
        let panels=scene.rootNode.childNodes.filter{$0.name=="S267AreaPanel"}
        guard scene.declaredRenderRecipe == .liveReference, old.count==2,
              old.allSatisfy({ node,light in node.parent === scene.rootNode && node.light === light && light.intensity==0 }),
              old[0].1.type == .spot, old[0].1.castsShadow, old[1].1.type == .directional,
              panels.count==2, panels.allSatisfy({$0.light?.type == .area && ($0.light?.intensity ?? 0)>0}),
              lights(scene).count==5 else {throw problem("unrecognized light rig")}
        func select(_ arm:String) {
            SCNTransaction.begin()
            SCNTransaction.disableActions=true
            for (node,light) in old {
                if arm=="B" { if node.light != nil {node.light=nil} }
                else if node.light == nil {node.light=light}
            }
            SCNTransaction.commit()
            SCNTransaction.flush()
        }
        defer {select("A")}
        var samples=[[String:Any]]()
        var checks=[[String:Any]]()
        let camera=String(describing:before)
        let root=scene.rootNode.childNodes.map{ObjectIdentifier($0)}
        let exposure=cam.camera?.exposureOffset
        save(label+"-config",["w":w,"h":h,"gpu":device.name,"format":view.colorPixelFormat.rawValue,
             "aa":view.antialiasingMode.rawValue,"camera":camera,"playing":view.isPlaying,
             "hdr":cam.camera?.wantsHDR ?? false,"filter":device.supports32BitFloatFiltering,
             "speed":view.preferredFramesPerSecond,"exposure":Double(exposure ?? 0)])
        func check() throws {
            guard thermal < 2, String(describing:cam.simdTransform)==camera, cam.camera?.exposureOffset==exposure,
                  scene.rootNode.childNodes.map({ObjectIdentifier($0)})==root else {throw problem("state drift or thermal")}
        }
        func render(_ arm:String,_ warm:Int,_ count:Int) throws ->[Double] {
            try check()
            select(arm)
            for _ in 0..<warm { _=try draw() }
            var times=[Double]()
            for _ in 0..<count { times.append(try draw()) }
            try check()
            return times
        }
        // Raw BGRA8 without alpha conversion. Store unique frames once per pose.
        var stored=Set<String>()
        func image(_ key:String,_ arm:String) throws {
            _=try render(arm,3,1)
            let bytes=try pixels()
            let hash=SHA256.hash(data:bytes).map{String(format:"%02x",$0)}.joined()
            if stored.insert(hash).inserted {
                let data=try (bytes as NSData).compressed(using:.zlib)
                try data.write(to:folder.appendingPathComponent(label+"-"+hash+".deflate"),options:.atomic)
            }
            checks.append(["key":key,"arm":arm,"sha":hash,"lights":lights(scene)])
        }
        try image("before","A")
        try image("same","A")
        try image("candidate","B")
        try image("restore","A")
        for (j,order) in ["AA","AB","BA","BA","AA","AB","AB","BA","AA"].enumerated() {
            for (k,ch) in order.enumerated() {
                let arm=String(ch)
                let t=try render(arm,4,8)
                samples.append(["pair":j,"side":k,"arm":arm,"ms":t,"thermal":thermal])
            }
        }
        try image("endB","B")
        try image("endA","A")
        save(label,["samples":samples,"images":checks])
        if label=="third" {
            var mirrors=[String:Any]()
            for arm in ["A","B"] {
                select(arm)
                let mirror=scene.makeTemporaryTopDownRenderScene()
                mirrors[arm]=lights(mirror)
            }
            save("mirror",mirrors)
        }
    }
}
#endif
