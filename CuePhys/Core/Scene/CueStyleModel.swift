import SceneKit
import UIKit
import CryptoKit
import os

enum CueStyleModel {
    private static let logger = Logger(subsystem: "com.youbilliards.cuephys", category: "CueStyleModel")
    private static let lock = NSLock()
    private static var uvGeometry: SCNGeometry?
    private static var uvIdentity: String?
    private static let imageLock = NSLock()
    private static var imageKeys: [String: String] = [:]
    private static let images = TableAssetImageCache(byteLimit: 48 * 1024 * 1024)
    static var retainedImageBytes: Int { images.retainedBytes }
    static func resetCache() {
        lock.lock(); uvGeometry = nil; uvIdentity = nil; lock.unlock()
        images.reset()
        imageLock.lock(); imageKeys.removeAll(); imageLock.unlock()
    }

    /// Blender exports the original mesh with new UVs only. Its node transforms
    /// are deliberately ignored: the existing cue hierarchy remains authoritative.
    static func geometry(preserving materials: [SCNMaterial]) -> SCNGeometry? {
        lock.lock(); defer { lock.unlock() }
        let identity = ModelAssetTrial.identity("CueUV", subdirectory: "CueStyles")
        if identity != uvIdentity { uvGeometry = nil; uvIdentity = identity }
        if uvGeometry == nil {
            guard let url = ModelAssetTrial.url("CueUV", subdirectory: "CueStyles") else { return nil }
            do {
                let scene = try SCNScene(url: url, options: [.checkConsistency: true])
                var candidates: [SCNGeometry] = []
                scene.rootNode.enumerateChildNodes { node, _ in
                    if let geometry = node.geometry,
                       geometry.materials.contains(where: { $0.name == "White_Wood" }) {
                        candidates.append(geometry)
                    }
                }
                guard candidates.count == 1 else {
                    logger.error("Expected one cue surface, found \(candidates.count)")
                    return nil
                }
                let geometry = candidates[0]
                // The prototype only needs material slot names; callers supply
                // their own independently mutable original material bindings.
                geometry.materials = geometry.materials.map { original in
                    let slot = SCNMaterial(); slot.name = original.name; return slot
                }
                uvGeometry = geometry
            } catch {
                logger.error("Cannot load cue UVs: \(String(describing: error), privacy: .public)")
                return nil
            }
        }
        guard let copy = uvGeometry?.copy() as? SCNGeometry else { return nil }
        var mapped: [SCNMaterial] = []
        for material in copy.materials {
            guard let original = materials.first(where: { $0.name == material.name }) else {
                logger.error("Cue UV material binding mismatch")
                return nil
            }
            mapped.append(original.copy() as! SCNMaterial)
        }
        copy.materials = mapped
        return copy
    }

    static func apply(_ style: CueStyle, to materials: [SCNMaterial], breakStyle: BreakCueStyle? = nil) -> Bool {
        let breaking = breakStyle != nil
        guard (breaking || style != .original), !materials.isEmpty else { return false }
        let resource = breakStyle?.resourceName ?? style.resourceName
        guard let albedo = image(resource),
              let roughness = image(resource + "_roughness"),
              let tip = image("CueTip_generated") else {
            logger.error("Missing cue textures: \(resource, privacy: .public)")
            return false
        }
        let small = !breaking && style.kind == .small
        let brass = small ? image("CueBrass_generated") : nil
        let brush = small ? image("CueBrass_roughness") : nil
        guard !small || (brass != nil && brush != nil) else {
            logger.error("Missing small cue finish textures")
            return false
        }
        for material in materials {
            switch material.name {
            case "White_Wood", "black_2":
                material.diffuse.contents = albedo
                material.roughness.contents = roughness
                material.metalness.contents = 0
                // The original normal texture uses the original UV layout.
                // Reusing it on the cylindrical atlas would distort the lighting.
                material.normal.contents = nil
            case "copp":
                if breaking {
                    material.diffuse.contents = UIColor(white: 0.115, alpha: 1)
                } else {
                    material.diffuse.contents = small
                        ? brass
                        : UIColor(red: 0.945, green: 0.926, blue: 0.87, alpha: 1)
                }
                material.metalness.contents = small ? 1 : 0
                material.lightingModel = .physicallyBased
                material.normal.contents = nil
                material.roughness.contents = small ? brush : NSNumber(value: breaking ? 0.58 : 0.28)
                material.roughness.intensity = small ? 0.65 : 1
                setBrassReflection(small, on: material)
            case "PiTou":
                // Both cue kinds share the same chalk and leather UVs.
                material.diffuse.contents = tip
                material.normal.contents = nil
                material.roughness.contents = NSNumber(value: 0.88)
                material.metalness.contents = 0
            default: continue
            }
            material.multiply.contents = UIColor.white
        }
        return true
    }

    // Selected finish D. Retain the brushed texture and warm midtones. Only
    // the brightest part of the panel reflection approaches neutral white,
    // before the room exposure curve and premultiplied cue fade.
    static let brassReflection = """

    float brassPeak = max(_output.color.r, max(_output.color.g, _output.color.b));
    float brassShine = smoothstep(0.78, 3.8, brassPeak);
    _output.color.rgb = mix(_output.color.rgb, float3(brassPeak), brassShine * 0.64);

    """

    private static func setBrassReflection(_ enabled: Bool, on material: SCNMaterial) {
        // Style changes reuse the ferrule. Preserve the room and cue fade code.
        var modifiers = material.shaderModifiers ?? [:]
        var fragment = modifiers[.fragment] ?? "#pragma body"
        guard fragment.contains(brassReflection) != enabled else { return }
        if enabled {
            fragment = fragment.replacingOccurrences(of: "#pragma body", with: "#pragma body" + brassReflection)
        } else {
            fragment = fragment.replacingOccurrences(of: brassReflection, with: "")
        }
        modifiers[.fragment] = fragment == "#pragma body" ? nil : fragment
        material.shaderModifiers = modifiers
    }

    private static func image(_ resource: String) -> UIImage? {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "png", subdirectory: "CueStyles") else { return nil }
        imageLock.lock()
        var key = imageKeys[resource]
        if key == nil, let data = try? Data(contentsOf: url) {
            let role = resource.hasSuffix("_roughness") ? "data" : "color"
            key = role + ":" + SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            imageKeys[resource] = key
        }
        imageLock.unlock()
        guard let key else { return nil }
        return images.image(for: key) { UIImage(contentsOfFile: url.path) }
    }

    static func preview(_ style: CueStyle, detail: Bool = false) -> UIImage? {
        image(style.resourceName + (detail ? "_detail" : "_preview"))
    }

    enum BreakPreview: String, CaseIterable { case preview, detail, tip }
    static func preview(_ style: BreakCueStyle, section: BreakPreview) -> UIImage? {
        image(style.resourceName + "_" + section.rawValue)
    }
}
