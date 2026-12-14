        guard let material=mats.first,mats.count==1,scene.declaredRenderRecipe == .liveReference,lights(scene).count==2,
              let a=material.shaderModifiers?[.surface],digest(a)=="REF19",
              let geo=material.shaderModifiers?[.geometry],geo.contains("bedWorld"),
              let url=Bundle.main.url(forResource:"ResponseProbe",withExtension:"bin"),
              let table=scene.tableNode,let slots=material.value(forKey:"contactUniforms") as? NSData,slots.length==256 else {throw problem("input")}
        let payload=try Data(contentsOf:url)
        guard SHA256.hash(data:payload).map({String(format:"%02x",$0)}).joined()=="BLOB19",
              let programs=try JSONSerialization.jsonObject(with:payload) as? [String:String],
              let fast=programs["fast"] else {throw problem("programs")}
        let codes=Array("NPSITBWOFXU").map{String($0)}
        var inventory=[[String:Any]]()
        typealias Record=(g:SCNGeometry,base:[SCNMaterial],variants:[String:[SCNMaterial]])
        var records=[Record]()
        var seen=Set<ObjectIdentifier>()
        func clone(_ m:SCNMaterial,_ shader:String) throws ->SCNMaterial {
            guard let b=m.copy() as? SCNMaterial,b !== m else{throw problem("copy")}
            var mods=m.shaderModifiers ?? [:]
            mods[.surface]=shader
            b.shaderModifiers=mods
            for key in ["contactUniforms","bakedRailAO","woodCoatRoughness"] where shader.contains(key) {
                guard let value=m.value(forKey:key) else {throw problem("binding "+key)}
                b.setValue(value,forKey:key)
            }
            return b
        }
        func flat(_ m:SCNMaterial)->SCNMaterial {
            let b=SCNMaterial()
            b.name=m.name
            b.lightingModel = .constant
            b.diffuse.contents=UIColor(red:0.83,green:0.16,blue:0.59,alpha:1)
            b.readsFromDepthBuffer=m.readsFromDepthBuffer
            b.writesToDepthBuffer=m.writesToDepthBuffer
            b.isDoubleSided=m.isDoubleSided
            b.cullMode=m.cullMode
            b.fillMode=m.fillMode
            b.colorBufferWriteMask=m.colorBufferWriteMask
            b.blendMode=m.blendMode
            if let g=m.shaderModifiers?[.geometry] {b.shaderModifiers=[.geometry:g]}
            return b
        }
        func collect(_ n:SCNNode,_ ball:Bool,_ cue:Bool=false) throws {
            if let g=n.geometry,seen.insert(ObjectIdentifier(g)).inserted {
                let base=g.materials
                var variants=Dictionary(uniqueKeysWithValues:(codes+["Z"]).map{($0,base)})
                for (i,m) in base.enumerated() {
                    let name=m.name ?? ""
                    let wood = !ball && !cue && ["Wood","BlackWood","MG_Gold"].contains(name)
                    let cloth=m===material
                    let opaque=m.transparency==1 && m.writesToDepthBuffer && m.readsFromDepthBuffer && (m.blendMode == .alpha || m.blendMode == .replace) && (m.transparent.contents==nil || m.transparent.contents is UIColor) && m.program==nil
                    let source=m.shaderModifiers?[.surface] ?? ""
                    var row:[String:Any]=["name":name,"cue":cue,"ball":ball,"opaque":opaque,"wood":wood,"cloth":cloth,"source":digest(source),"node":n.name ?? "","hidden":n.isHidden]
                    if ball && source.contains("filteredRoom") && source.contains("reflectionResponse") {
                        row["filtered"]=m.value(forKey:"filteredRoom") != nil
                        row["response"]=m.value(forKey:"reflectionResponse") != nil
                        row["R"]=source.contains("v2FilteredReflection(filteredRoom,")
                    }
                    if cloth {
                        for arm in ["N","P","S","I"] {
                            guard let code=programs[arm] else {throw problem("missing shader")}
                            variants[arm]![i]=try clone(m,code)
                        }
                    }
                    if wood && opaque {
                        let needle="float3 clipped[8];int count=0;"
                        if source.components(separatedBy:needle).count==2 {
                            let change=source.replacingOccurrences(of:needle,with:fast+"\n"+needle)
                            variants["X"]![i]=try clone(m,change)
                            variants["N"]![i]=try clone(m,source)
                            let painted=change.replacingOccurrences(of:"if(all(hemi19<0.0)) return 0.0;",with:"if(all(hemi19<0.0)) return 1.3;").replacingOccurrences(of:"if(all(hemi19>=0.0)){",with:"if(all(hemi19>=0.0)){return 0.0;")
                            variants["Z"]![i]=try clone(m,painted)
                            row["X"]=digest(change)
                        }
                    }
                    if cloth || opaque {
                        let simple=flat(m)
                        let tags=cue ? ["U"] : cloth ? ["T","F"] : (ball ? ["B","O","F"] : (wood ? ["W","O","F"]:["O","F"]))
                        for key in tags {variants[key]![i]=simple}
                    }
                    inventory.append(row)
                }
                if !base.isEmpty {records.append((g,base,variants))}
            }
            for c in n.childNodes {try collect(c,ball,cue)}
        }
        for n in scene.allBallNodes.values {try collect(n,true)}
        if let stick=scene.cueStick {try collect(stick.rootNode,false,true)}
        try collect(table,false)
        save(label+"-inventory",["materials":inventory,"geo":geo,"sha":digest(a),"groups":records.count,
            "brightness":Double(UIScreen.main.brightness),"battery":UIDevice.current.batteryState.rawValue,
            "lowPower":ProcessInfo.processInfo.isLowPowerModeEnabled,"visible":scene.allBallNodes.values.filter{!$0.isHidden && $0.opacity>0}.count])
        func select(_ arm:String) {
            SCNTransaction.begin()
            SCNTransaction.disableActions=true
            for v in records { v.g.materials = arm=="A" ? v.base : v.variants[arm]! }
            SCNTransaction.commit()
            SCNTransaction.flush()
        }
        defer {select("A")}
