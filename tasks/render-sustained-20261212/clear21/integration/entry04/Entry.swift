import SceneKit

// Isolated interactive build only. No fixture, input playback or account changes.
enum R21Entry {
    static func requested(bundle: String?, arguments: [String]) -> Bool {
        #if DEBUG
        return bundle == "com.youbilliards.r21user" &&
            arguments.filter { $0.hasPrefix("-r21.") } == ["-r21.enabled"] &&
            !arguments.contains("-rendering.referenceCloth") &&
            !arguments.contains(ClothShadowProgram.disableArgument)
        #else
        return false
        #endif
    }

    static let enabled = requested(bundle: Bundle.main.bundleIdentifier,
                                   arguments: ProcessInfo.processInfo.arguments)

    // Compare model nodes in the material-preparation transaction. Presentation
    // may still refer to the preceding generation. No per-frame traversal.
    static func matches(_ root: SCNNode, _ nodes: [SCNNode]) -> Bool {
        let rig = MobileReferenceLighting.rig
        let panels = rig.panels
        guard nodes.count == 2, panels.count == 2, nodes[0] !== nodes[1], root.light == nil else { return false }
        var found = 0
        root.enumerateChildNodes { node, _ in
            if node.light != nil { found += 1 }
        }
        guard found == 2 else { return false }
        for (node, panel) in zip(nodes, panels) {
            let expected = SCNNode()
            expected.transform = panel.transform
            let size = SIMD3<Float>(Float(2 * simd_length(panel.u)), Float(2 * simd_length(panel.v)), 0)
            let intensity = 15000 * CGFloat(rig.radiance / 44.5714854 * panel.area * panel.gain)
            guard node.parent === root, node.name == "S267AreaPanel", !node.isHidden,
                  node.opacity == 1, node.animationKeys.isEmpty, !node.hasActions,
                  node.constraints?.isEmpty != false, node.simdPivot == matrix_identity_float4x4,
                  node.simdTransform == expected.simdTransform, let light = node.light,
                  light.type == .area, light.areaType == .rectangle, light.areaExtents == size,
                  light.doubleSided, !light.drawsArea, !light.castsShadow,
                  light.intensity == intensity, light.attenuationEndDistance == 10,
                  light.animationKeys.isEmpty, light.temperature == SCNLight().temperature,
                  (light.color as? NSObject)?.isEqual(SCNLight().color) == true else { return false }
        }
        return true
    }

    // Restore only the exact program we own. Never alter shared live material
    // through a preview copy. Retain unrelated modifiers and uniform payloads.
    static func restore(_ material: SCNMaterial) {
        guard material.name == "TaiNi", var mods = material.shaderModifiers,
              let surface = mods[.surface], GuardComboContactArrayShader.sha256(surface) == R21Cloth.candidate,
              let original = R21Cloth.resolve(surface, context: nil), original != surface else { return }
        mods[.surface] = original
        material.shaderModifiers = mods
    }
}
