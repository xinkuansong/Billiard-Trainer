import SceneKit
import Metal

/// Called only from the two preparation sites in MobileReferenceLighting.
/// A second visit to an already lit table cannot promote a new source.
extension R21Cloth {
    static func prepare(_ m: SCNMaterial, in scene: AngleTrainingScene, enabled: Bool,
                        origin: Origin, filtering: Bool?, slots: Int,
                        support: DailyClothSupportExperiment.State, prototype: Bool, ltc: Bool) {
        guard m.name == "TaiNi", var final = m.shaderModifiers, let current = final[.surface] else { return }
        if origin == .other || !enabled {
            if let previous = resolve(current, context: nil), previous != current {
                final[.surface] = previous
                m.shaderModifiers = final
            }
            return
        }
        let panels = scene.recipeLightNodes
        let context = Context(
            enabled: enabled, page: scene.tablePreferencePage,
            recipe: scene.declaredRenderRecipe, supportsFloatFiltering: filtering,
            origin: origin, state: support,
            generatedSlots: slots, boundSlots: scene.contactOcclusion?.capacity,
            uniformBytes: (m.value(forKey: "contactUniforms") as? Data)?.count,
            hasStaticField: scene.staticClothIrradiance != nil,
            hasLTC: ltc, prototype: prototype,
            hasOtherProgram: m.program != nil || final[.lightingModel] != nil,
            twoReferencePanels: panels.count == 2 && panels.allSatisfy {
                $0.parent === scene.rootNode && $0.name == "S267AreaPanel" &&
                !$0.isHidden && $0.light?.type == .area && $0.light?.castsShadow == false
            },
            geometrySHA: final[.geometry].map(GuardComboContactArrayShader.sha256),
            fragmentSHA: final[.fragment].map(GuardComboContactArrayShader.sha256))
        if let next = resolve(current, context: context), next != current {
            final[.surface] = next
            m.shaderModifiers = final
        }
    }

    static func recheck(_ m: SCNMaterial, in scene: AngleTrainingScene, enabled: Bool) {
        guard let current = m.shaderModifiers?[.surface],
              GuardComboContactArrayShader.sha256(current) == candidate else { return }
        #if DEBUG
        let prototype = scene.usesClothLightingPrototype
        #else
        let prototype = false
        #endif
        // Only the exact, already installed W69 B can take this path.
        let state = scene.safeClothSupportState
        prepare(m, in: scene, enabled: enabled && scene.clothSupportRequest == state.request &&
                ClothShadowProgram.requested(), origin: .revalidateOwned,
                filtering: MTLCreateSystemDefaultDevice()?.supports32BitFloatFiltering,
                slots: state.capacity, support: state, prototype: prototype, ltc: scene.clothSpecularLTC != nil)
    }
}
