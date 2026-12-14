        guard let material=mats.first,mats.count==1,scene.declaredRenderRecipe == .liveReference,lights(scene).count==2,
              let a=material.shaderModifiers?[.surface],digest(a)=="REF18",
              let url=Bundle.main.url(forResource:"ResponseProbe",withExtension:"bin"),
              let payload=try? Data(contentsOf:url),
              SHA256.hash(data:payload).map({String(format:"%02x",$0)}).joined()=="BLOB18",
              let programs=try JSONSerialization.jsonObject(with:payload) as? [String:String],
              let pre=programs["pre"],let g=programs["W"],let d=programs["D"],
              let balls=material.value(forKey:"contactUniforms") as? NSData,balls.length==256 else {throw problem("cloth input")}
        let sub=SCNScene()
        sub.background.contents=UIColor.black
        let sheetMat=material.copy() as! SCNMaterial
        let eye=SCNNode()
        eye.camera=cam.camera?.copy() as? SCNCamera
        eye.camera?.wantsHDR=false
        eye.simdTransform=cam.simdWorldTransform
        sub.rootNode.addChildNode(eye)
        var nodes=0
        scene.tableNode?.enumerateChildNodes { n,_ in
            guard let geometry=n.geometry,geometry.materials.contains(where:{$0===material}) else{return}
            let geom=geometry.copy() as! SCNGeometry
            geom.materials=geometry.materials.map { m in
                if m===material{return sheetMat}
                let empty=m.copy() as! SCNMaterial
                empty.colorBufferWriteMask=[]
                return empty
            }
            let proxy=SCNNode(geometry:geom)
            proxy.simdTransform=n.simdWorldTransform
            proxy.pivot=n.pivot
            sub.rootNode.addChildNode(proxy);nodes+=1
        }
        guard nodes>0 && sheetMat !== material else {throw problem("no cloth")}
        sheetMat.shaderModifiers=[.surface:pre,.fragment:"#pragma body\n_output.color=float4(_surface.emission.rgb,1.f);"]
        sheetMat.setValue(balls,forKey:"contactUniforms")
        let writer=SCNRenderer(device:device,options:nil)
        writer.scene=sub;writer.pointOfView=eye;writer.autoenablesDefaultLighting=false
        let cd=MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.rg16Float,width:w,height:h,mipmapped:false)
        cd.storageMode = .private;cd.usage=[.renderTarget,.shaderRead]
        guard let sheet=device.makeTexture(descriptor:cd) else {throw problem("sheet")}
        cd.pixelFormat = .depth32Float_stencil8;cd.usage = .renderTarget;cd.storageMode = .memoryless
        guard let z=device.makeTexture(descriptor:cd) else {throw problem("z")}
        func encode(_ cb:MTLCommandBuffer) {
            let p=MTLRenderPassDescriptor()
            p.colorAttachments[0].texture=sheet;p.colorAttachments[0].loadAction = .clear;p.colorAttachments[0].storeAction = .store
            p.colorAttachments[0].clearColor=MTLClearColorMake(0,0,0,1)
            p.depthAttachment.texture=z;p.depthAttachment.loadAction = .clear;p.depthAttachment.storeAction = .dontCare
            p.stencilAttachment.texture=z;p.stencilAttachment.loadAction = .clear;p.stencilAttachment.storeAction = .dontCare
            writer.render(atTime:1,viewport:CGRect(x:0,y:0,width:w,height:h),commandBuffer:cb,passDescriptor:p)
        }
        let old18=material.shaderModifiers
        let prop=SCNMaterialProperty(contents:sheet)
        func select(_ arm:String) {
            SCNTransaction.begin()
            SCNTransaction.disableActions=true
            var m=old18 ?? [:]
            m[.surface]=arm=="D" ? d:(arm=="G" ? g:a)
            material.setValue(prop,forKey:"base17")
            material.shaderModifiers=m
            SCNTransaction.commit()
            SCNTransaction.flush()
        }
        defer {material.shaderModifiers=old18;material.setValue(nil,forKey:"base17");SCNTransaction.flush()}
        save(label+"-shader",["A":digest(a),"G":digest(g),"D":digest(d),"pre":digest(pre),"count":nodes,"size":sheet.allocatedSize,"depth":z.allocatedSize,"brightness":Double(UIScreen.main.brightness),"lowPower":ProcessInfo.processInfo.isLowPowerModeEnabled,"battery":UIDevice.current.batteryState.rawValue])
