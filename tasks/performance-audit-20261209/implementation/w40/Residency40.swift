// Isolated G1. One wake only. Never create textures by pathname or decode material images.
final class WakeLease40: @unchecked Sendable {
    private let queue = DispatchQueue(label: "daily.residency40", qos: .userInteractive)
    private let request: () -> Void
    private let end: () -> Void
    private var live=false  // accessed only by queue
    private init(request:@escaping ()->Void, end:@escaping ()->Void) {
        self.request=request
        self.end=end
    }
    func begin() {
        let offered=CACurrentMediaTime()
        queue.async { [self] in
            guard !live else {return}
            live=true
            let t=CACurrentMediaTime()
            request()
            LampMotion.shared.log(["k":"begin40","offered":offered,"t":t,"end":CACurrentMediaTime()])
        }
    }
    func finish(_ reason:String) {
        queue.async { [self] in
            guard live else {return}
            live=false
            let t=CACurrentMediaTime()
            end()
            LampMotion.shared.log(["k":"end40","reason":reason,"t":t,"end":CACurrentMediaTime()])
        }
    }
    @MainActor static func make(_ view:Host38,_ scene:SCNScene) -> WakeLease40? {
        let start=CACurrentMediaTime()
        var result:[[String:Any]]=[]
        var external=[String:Int]()
        func record(_ status:String) {
            LampMotion.shared.write("residency40",["status":status,"resources":result,"other":external,
                "setupMS":(CACurrentMediaTime()-start)*1000])
        }
        guard #available(iOS 18.0,*),let device=view.device,device.supportsFamily(.apple6),
              view.scene === scene,view.window != nil else {record("unavailable");return nil}
        var seen=Set<ObjectIdentifier>()
        var materials=Set<ObjectIdentifier>()
        var textures:[MTLTexture]=[]
        func add(_ prop:SCNMaterialProperty,_ name:String) {
            guard let content=prop.contents else {return}
            guard let tex=content as? MTLTexture else {
                external[String(describing:type(of:content)),default:0]+=1
                return
            }
            guard tex.device === device, tex.storageMode != .memoryless, !tex.isFramebufferOnly,
                tex.parent == nil,tex.buffer == nil,tex.heap == nil,tex.allocatedSize>0,
                seen.insert(ObjectIdentifier(tex)).inserted else {return}
            textures.append(tex)
            result.append(["role":name,"name":tex.label ?? "", "width":tex.width,"height":tex.height,
                           "format":tex.pixelFormat.rawValue,"bytes":tex.allocatedSize])
        }
        let custom=["leatherMicroNormal","leatherMicroRoughness","woodCoatRoughness","bedRailVisibility",
                    "bakedRailAO","pocketVolume","filteredRoom","roomReflection","reflectionResponse",
                    "h18Table0","h18Table1","temporalField0","temporalField1"]
        func visit(_ node:SCNNode) {
            guard !node.isHidden,node.opacity>0 else {return}
            for m in node.geometry?.materials ?? [] where materials.insert(ObjectIdentifier(m)).inserted {
                let prefix=(m.name ?? "unnamed")+"."
                add(m.diffuse,prefix+"diffuse")
                add(m.normal,prefix+"normal")
                add(m.roughness,prefix+"roughness")
                add(m.ambientOcclusion,prefix+"occlusion")
                add(m.emission,prefix+"emission")
                let shaders=m.shaderModifiers?.values.joined(separator:" ") ?? ""
                for key in custom where shaders.contains(key) {
                    if let property=m.value(forKey:key) as? SCNMaterialProperty {add(property,prefix+key)}
                }
            }
            for child in node.childNodes {visit(child)}
        }
        visit(scene.rootNode)
        guard !textures.isEmpty else {record("empty");return nil}
        let desc=MTLResidencySetDescriptor()
        desc.label="Wake40.bound"
        desc.initialCapacity=textures.count
        do {
            let group=try device.makeResidencySet(descriptor:desc)
            for tex in textures {group.addAllocation(tex)}
            group.commit()
            guard group.allocationCount==textures.count else {record("count mismatch");return nil}
            record("ready")
            return WakeLease40(request:{group.requestResidency()},end:{group.endResidency()})
        } catch {
            record("unsupported: "+String(describing:error))
            return nil
        }
    }
}
