import SceneKit
import Metal
import UIKit

/// Room-baked reflection environment for the reference ball shader.
///
/// The v62 ball shader used to fall back to an analytic grey "world"
/// (`v62World`) for every reflected ray that missed the cloth and the light
/// panels. Once the baked training room became the visible surroundings, that
/// grey gradient no longer matched anything on screen and read as a milky film
/// over the balls. The probe renders the calibrated room into an equirectangular
/// radiance map (from the table centre at ball height) and projects its upper
/// hemisphere to 9 SH coefficients, so glossy reflection and diffuse ambient
/// stay independent of the decorative light switch. Cloth reflection and the two
/// light panels stay analytic (they are per-ball exact already).
///
/// Only ball materials consume the probe; cloth, rails, cue, leather and room
/// shading are untouched.
final class RoomReflectionProbe {
    static let width = 512
    static let height = 256
    static let faceSize = 128

    let texture: MTLTexture
    let property: SCNMaterialProperty
    /// Upper-hemisphere irradiance / π as SH9 (order: 00, 1-1, 10, 11, 2-2, 2-1, 20, 21, 22).
    let irradianceSH: [SIMD3<Float>]
    /// Mean radiance of the floor under the table (table hidden during the bake).
    /// Balls below the table plane (pocket net, return rail) see this instead of cloth.
    let floorRadiance: SIMD3<Float>
    let style: RoomStyle?

    static let shaderArgumentNames: [String] = ["roomReflection", "roomFloor"] + (0..<9).map { "roomSH\($0)" }

    private let prefilterLock = NSLock()
    private var prefilterAttempted = false
    private var filtered: PrefilteredReflection?

    /// Bounded by the owning probe cache; failures log once and retain reference rendering.
    func prefiltered() -> PrefilteredReflection? {
        prefilterLock.lock(); defer { prefilterLock.unlock() }
        if prefilterAttempted { return filtered }
        prefilterAttempted = true
        do {
            filtered = try PrefilteredReflection(source: texture)
            if let filtered {
                print("[PrefilteredReflection] style=\(style?.rawValue ?? "neutral") version=\(PrefilteredReflection.algorithmVersion) ms=\(filtered.generationMilliseconds) bytes=\(filtered.allocatedBytes)")
            }
        } catch {
            print("[PrefilteredReflection] reference fallback style=\(style?.rawValue ?? "neutral"): \(error)")
        }
        return filtered
    }

    // MARK: - Direction ↔ equirect mapping (must match `v62Room` in the ball shader)

    static func uv(for d: SIMD3<Float>) -> SIMD2<Float> {
        let u = atan2(d.x, -d.z) / (2 * .pi) + 0.5
        let v = acos(max(-1, min(1, d.y))) / .pi
        return SIMD2<Float>(u, v)
    }

    static func direction(u: Float, v: Float) -> SIMD3<Float> {
        let phi = (u - 0.5) * 2 * .pi
        let theta = v * .pi
        let st = sin(theta)
        return SIMD3<Float>(st * sin(phi), cos(theta), -st * cos(phi))
    }

    // MARK: - Cube faces

    struct Face {
        let forward: SIMD3<Float>
        let up: SIMD3<Float>
        let size: Int
        /// Linear RGB, row-major, top row first.
        let linear: [SIMD3<Float>]

        var right: SIMD3<Float> { simd_normalize(simd_cross(forward, up)) }
    }

    /// Camera bases for the six faces; `up` is the screen-up vector of each render.
    static let faceBases: [(forward: SIMD3<Float>, up: SIMD3<Float>)] = [
        (SIMD3(1, 0, 0), SIMD3(0, 1, 0)), (SIMD3(-1, 0, 0), SIMD3(0, 1, 0)),
        (SIMD3(0, 1, 0), SIMD3(0, 0, -1)), (SIMD3(0, -1, 0), SIMD3(0, 0, 1)),
        (SIMD3(0, 0, 1), SIMD3(0, 1, 0)), (SIMD3(0, 0, -1), SIMD3(0, 1, 0))
    ]

    /// Resample six 90° faces into an equirectangular linear radiance map.
    static func equirect(faces: [Face], width: Int = width, height: Int = height) -> [SIMD3<Float>] {
        precondition(faces.count == 6)
        let rights = faces.map(\.right)
        var out = [SIMD3<Float>](repeating: .zero, count: width * height)
        if height == 0 { return out }
        var columnTrig = [SIMD2<Float>](repeating: .zero, count: width)
        for x in 0..<width {
            let u = (Float(x) + 0.5) / Float(width)
            let phi = (u - 0.5) * 2 * .pi
            columnTrig[x] = SIMD2<Float>(sin(phi), cos(phi))
        }
        out.withUnsafeMutableBufferPointer { out in
            for y in 0..<height {
                let v = (Float(y) + 0.5) / Float(height)
                let theta = v * .pi
                let st = sin(theta)
                let ct = cos(theta)
                for x in 0..<width {
                    let phi = columnTrig[x]
                    let d = SIMD3<Float>(st * phi.x, ct, -st * phi.y)
                    var best = 0
                    var bestDepth: Float = -1
                    for i in 0..<6 {
                        let depth = simd_dot(d, faces[i].forward)
                        if depth > bestDepth { bestDepth = depth; best = i }
                    }
                    let face = faces[best]
                    let sx = simd_dot(d, rights[best]) / bestDepth
                    let sy = simd_dot(d, face.up) / bestDepth
                    let px = min(face.size - 1, max(0, Int((sx + 1) * 0.5 * Float(face.size))))
                    let py = min(face.size - 1, max(0, Int((1 - sy) * 0.5 * Float(face.size))))
                    out[y * width + x] = face.linear[py * face.size + px]
                }
            }
        }
        return out
    }

    // MARK: - SH irradiance

    /// Project radiance to SH9 and pre-multiply the cosine-lobe convolution so the
    /// shader evaluates `E(n)/π` directly. Directions with `y < 0` are the cloth,
    /// which the ball shader integrates analytically, so they are excluded here.
    static func irradianceSH(equirect map: [SIMD3<Float>], width: Int = width, height: Int = height,
                             upperHemisphereOnly: Bool = true) -> [SIMD3<Float>] {
        // Integrate on a 4× decimated grid (box-averaged): SH9 cannot represent
        // finer detail anyway, and this keeps the CPU cost well under a frame.
        let step = max(1, min(width, height) / 64)
        let sw = width / step, shh = height / step
        var c0 = SIMD3<Float>.zero, c1 = SIMD3<Float>.zero, c2 = SIMD3<Float>.zero, c3 = SIMD3<Float>.zero
        var c4 = SIMD3<Float>.zero, c5 = SIMD3<Float>.zero, c6 = SIMD3<Float>.zero, c7 = SIMD3<Float>.zero
        var c8 = SIMD3<Float>.zero
        let dPhi = 2 * Float.pi / Float(sw)
        let dTheta = Float.pi / Float(shh)
        let cellScale = 1 / Float(step * step)
        map.withUnsafeBufferPointer { map in
            for y in 0..<shh {
                let v = (Float(y) + 0.5) / Float(shh)
                let theta = v * .pi
                let weight = sin(theta) * dTheta * dPhi
                for x in 0..<sw {
                    let d = direction(u: (Float(x) + 0.5) / Float(sw), v: v)
                    if upperHemisphereOnly && d.y < 0 { continue }
                    var sum = SIMD3<Float>.zero
                    for yy in 0..<step { for xx in 0..<step { sum += map[(y * step + yy) * width + x * step + xx] } }
                    let radiance = sum * (cellScale * weight)
                    let (px, py, pz) = (d.x, d.y, d.z)
                    c0 += radiance * 0.282095
                    c1 += radiance * (0.488603 * py); c2 += radiance * (0.488603 * pz); c3 += radiance * (0.488603 * px)
                    c4 += radiance * (1.092548 * px * py); c5 += radiance * (1.092548 * py * pz)
                    c6 += radiance * (0.315392 * (3 * pz * pz - 1)); c7 += radiance * (1.092548 * px * pz)
                    c8 += radiance * (0.546274 * (px * px - py * py))
                }
            }
        }
        var coefficients = [c0, c1, c2, c3, c4, c5, c6, c7, c8]
        // Cosine-lobe convolution (Ramamoorthi–Hanrahan) divided by π.
        let a0: Float = 1.0, a1: Float = 2.0 / 3.0, a2: Float = 1.0 / 4.0
        coefficients[0] *= a0
        for i in 1...3 { coefficients[i] *= a1 }
        for i in 4...8 { coefficients[i] *= a2 }
        return coefficients
    }

    static func shBasis(_ d: SIMD3<Float>) -> [Float] {
        let (x, y, z) = (d.x, d.y, d.z)
        return [0.282095,
                0.488603 * y, 0.488603 * z, 0.488603 * x,
                1.092548 * x * y, 1.092548 * y * z, 0.315392 * (3 * z * z - 1),
                1.092548 * x * z, 0.546274 * (x * x - y * y)]
    }

    /// CPU twin of the shader's `v62RoomIrradiance` for tests.
    static func irradianceOverPi(_ sh: [SIMD3<Float>], normal n: SIMD3<Float>) -> SIMD3<Float> {
        let basis = shBasis(n)
        var result = SIMD3<Float>.zero
        for i in 0..<9 { result += sh[i] * basis[i] }
        return simd_max(result, .zero)
    }

    // MARK: - Construction

    init?(linear: [SIMD3<Float>], width: Int = width, height: Int = height,
          sh: [SIMD3<Float>], floorRadiance: SIMD3<Float>, style: RoomStyle?, device: MTLDevice) {
        precondition(linear.count == width * height && sh.count == 9)
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .rgba16Float, width: width, height: height, mipmapped: true)
        descriptor.usage = .shaderRead
        descriptor.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: descriptor) else { return nil }
        var halves = [UInt16](repeating: 0, count: width * height * 4)
        for i in 0..<(width * height) {
            let c = linear[i]
            halves[i * 4] = Self.half(c.x); halves[i * 4 + 1] = Self.half(c.y)
            halves[i * 4 + 2] = Self.half(c.z); halves[i * 4 + 3] = Self.half(1)
        }
        texture.replace(region: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0,
                        withBytes: halves, bytesPerRow: width * 8)
        if let queue = device.makeCommandQueue(), let buffer = queue.makeCommandBuffer(),
           let blit = buffer.makeBlitCommandEncoder() {
            blit.generateMipmaps(for: texture)
            blit.endEncoding()
            buffer.commit()
            buffer.waitUntilCompleted()
        }
        self.texture = texture
        self.property = SCNMaterialProperty(contents: texture)
        self.irradianceSH = sh
        self.floorRadiance = floorRadiance
        self.style = style
    }

    /// IEEE-754 binary16 encoding (no `Float16` dependency on the host arch).
    static func half(_ value: Float) -> UInt16 {
        let bits = value.bitPattern
        let sign = UInt16((bits >> 16) & 0x8000)
        var exponent = Int((bits >> 23) & 0xFF) - 127 + 15
        var mantissa = bits & 0x7F_FFFF
        if exponent <= 0 {
            if exponent < -10 { return sign }
            mantissa |= 0x80_0000
            let shift = UInt32(14 - exponent)
            return sign | UInt16(mantissa >> shift)
        }
        if exponent >= 0x1F { return sign | 0x7C00 }
        // Round to nearest even.
        let rounded = mantissa + 0x0FFF + ((mantissa >> 13) & 1)
        if rounded & 0x80_0000 != 0 { exponent += 1; mantissa = 0 } else { mantissa = rounded }
        if exponent >= 0x1F { return sign | 0x7C00 }
        return sign | UInt16(exponent << 10) | UInt16(mantissa >> 13)
    }

    // MARK: - Shader binding

    func install(on material: SCNMaterial, usesPrefilteredReflection: Bool? = nil) {
        if let source = material.shaderModifiers?[.surface],
           (usesPrefilteredReflection ?? MobileReferenceLighting.specializedProfile.usesReflection) || source.contains("// v2SplitSum") {
            if let filtered = prefiltered() {
                let transformed = MobileReferenceLighting.filteredBallShader(source)
                if transformed != source { material.shaderModifiers?[.surface] = transformed }
                filtered.install(on: material)
            } else {
                let transformed = MobileReferenceLighting.referenceBallShader(source)
                if transformed != source { material.shaderModifiers?[.surface] = transformed }
            }
        }
        material.setValue(property, forKey: "roomReflection")
        material.setValue(NSValue(scnVector3: SCNVector3(floorRadiance.x, floorRadiance.y, floorRadiance.z)), forKey: "roomFloor")
        for (i, c) in irradianceSH.enumerated() {
            material.setValue(NSValue(scnVector3: SCNVector3(c.x, c.y, c.z)), forKey: "roomSH\(i)")
        }
    }

    /// Bind to every ball-shader material under `node`.
    func install(on node: SCNNode, usesPrefilteredReflection: Bool? = nil) {
        func update(_ node: SCNNode) {
            for material in node.geometry?.materials ?? [] {
                guard material.shaderModifiers?[.surface]?.contains("roomReflection") == true else { continue }
                install(on: material, usesPrefilteredReflection: usesPrefilteredReflection)
            }
        }
        update(node); node.enumerateChildNodes { node, _ in update(node) }
    }

    // MARK: - Neutral fallback (pre-room transient)

    private static let neutralLock = NSLock()
    private static var neutralProbe: RoomReflectionProbe?

    /// The legacy v62 grey world, used until a room probe is available.
    static var neutral: RoomReflectionProbe? {
        neutralLock.lock()
        defer { neutralLock.unlock() }
        if let neutralProbe { return neutralProbe }
        guard let device = MTLCreateSystemDefaultDevice() else { return nil }
        var map = [SIMD3<Float>](repeating: .zero, count: width * height)
        for y in 0..<height {
            let d = direction(u: 0, v: (Float(y) + 0.5) / Float(height))
            let value = Float(MobileReferenceLighting.rig.environmentBase)
                + Float(MobileReferenceLighting.rig.environmentHorizon) * pow(1 - abs(d.y), 2)
            for x in 0..<width { map[y * width + x] = SIMD3<Float>(repeating: value) }
        }
        let sh = irradianceSH(equirect: map)
        neutralProbe = RoomReflectionProbe(linear: map, sh: sh,
                                           floorRadiance: SIMD3<Float>(repeating: Float(MobileReferenceLighting.rig.environmentBase)),
                                           style: nil, device: device)
        return neutralProbe
    }

    // MARK: - Room bake

    /// Inputs to the static room/table bake. Ball layout and viewing camera are
    /// deliberately absent: neither is part of the isolated bake scene below.
    struct Inputs: Hashable {
        let room: RoomStyle
        let table: TableStyle
        let cloth: ClothColor
        let sights: Bool
        let profile: String
        let mergesClothSupport: Bool
        let factorsClothBRDF: Bool
        let clothPrototype: Bool
        let safeClothSupport: String

        init(style: RoomStyle, scene: AngleTrainingScene) {
            room = style
            table = scene.installedTableStyle
            cloth = scene.installedClothColor
            sights = scene.showsTableSights
            profile = scene.renderingProfile.rawValue
            mergesClothSupport = scene.mergesDailyClothSupport
            factorsClothBRDF = scene.factorsDailyClothBRDF
            safeClothSupport = scene.safeClothSupportState.probeCacheIdentity + "|clothLTC=" + scene.clothLTCState
            #if DEBUG
            clothPrototype = scene.usesClothLightingPrototype
            #else
            clothPrototype = false
            #endif
        }
    }

    private static let cacheLock = NSLock()
    // Preserve the old three-room retention budget when adding appearance variants.
    static let cacheCapacity = RoomStyle.allCases.count
    private static var cache: [Inputs: RoomReflectionProbe] = [:]
    private static var recentlyUsed: [Inputs] = []
    private static var cacheGeneration: UInt64 = 0

    /// Cache immutable textures, never the live scene or its mutable materials.
    static func probe(for style: RoomStyle, scene: AngleTrainingScene) -> RoomReflectionProbe? {
        let inputs = Inputs(style: style, scene: scene)
        cacheLock.lock()
        if let cached = cache[inputs] {
            recentlyUsed.removeAll { $0 == inputs }
            recentlyUsed.append(inputs)
            cacheLock.unlock()
            return cached
        }
        let generation = cacheGeneration
        cacheLock.unlock()
        guard let baked = bake(scene: scene, style: style) else { return neutral }
        cacheLock.lock()
        defer { cacheLock.unlock() }
        // Another caller may have completed this same input while we rendered.
        if let cached = cache[inputs] {
            recentlyUsed.removeAll { $0 == inputs }
            recentlyUsed.append(inputs)
            return cached
        }
        guard generation == cacheGeneration else { return baked }
        cache[inputs] = baked
        recentlyUsed.append(inputs)
        while recentlyUsed.count > cacheCapacity {
            cache.removeValue(forKey: recentlyUsed.removeFirst())
        }
        return baked
    }

    private static let bakeQueue = DispatchQueue(label: "qiuji.room-reflection", qos: .userInitiated)

    static func cached(for inputs: Inputs) -> RoomReflectionProbe? {
        cacheLock.lock(); defer { cacheLock.unlock() }
        guard let probe = cache[inputs] else { return nil }
        recentlyUsed.removeAll { $0 == inputs }
        recentlyUsed.append(inputs)
        return probe
    }

    /// The synchronous API remains available to offline renderers. Interactive
    /// entry renders immutable copies off-main and publishes only the finished probe.
    static func prepareAsync(inputs: Inputs, scene: AngleTrainingScene,
                             usesPrefilteredReflection: Bool,
                             completion: @escaping (RoomReflectionProbe?) -> Void) {
        precondition(Thread.isMainThread)
        if let probe = cached(for: inputs) { completion(probe); return }
        guard let snapshot = captureBake(scene: scene, style: inputs.room) else { completion(nil); return }
        cacheLock.lock()
        let generation = cacheGeneration
        cacheLock.unlock()
        bakeQueue.async {
            let probe = autoreleasepool { cached(for: inputs) ?? bake(input: snapshot.assemble()) }
            if usesPrefilteredReflection { _ = probe?.prefiltered() }
            cacheLock.lock()
            let valid = generation == cacheGeneration
            if valid, let probe, cache[inputs] == nil {
                cache[inputs] = probe
                recentlyUsed.append(inputs)
                while recentlyUsed.count > cacheCapacity {
                    cache.removeValue(forKey: recentlyUsed.removeFirst())
                }
            }
            cacheLock.unlock()
            DispatchQueue.main.async {
                cacheLock.lock()
                let stillValid = generation == cacheGeneration
                cacheLock.unlock()
                completion(valid && stillValid ? probe : nil)
            }
        }
    }

    static func trimToMostRecent() {
        cacheLock.lock(); defer { cacheLock.unlock() }
        cacheGeneration &+= 1
        while recentlyUsed.count > 1 { cache.removeValue(forKey: recentlyUsed.removeFirst()) }
    }

    static func resetCache() {
        cacheLock.lock()
        cacheGeneration &+= 1
        cache.removeAll()
        recentlyUsed.removeAll()
        cacheLock.unlock()
        neutralLock.lock(); neutralProbe = nil; neutralLock.unlock()
    }

    /// Render only static room/table/light copies from table centre at ball height.
    /// Live visibility, materials, cameras and contact-shadow uniforms stay untouched.
    struct BakeInput {
        let scene: SCNScene
        let table: SCNNode?
        let centre: SCNVector3
        let style: RoomStyle
    }

    /// Capture on the live scene's owning thread. The worker only sees these copies.
    static func prepareBake(scene: AngleTrainingScene, style: RoomStyle) -> BakeInput? {
        captureBake(scene: scene, style: style)?.assemble()
    }

    /// Keep USD import and legacy image decoding on the bake queue for interactive entry.
    /// The snapshot holds the immutable carpet pattern and ceiling image, without live materials.
    private struct Snapshot {
        let input: BakeInput
        let textures: BakedTrainingRoom.ReflectionTextures

        func assemble() -> BakeInput {
            let source = BakedTrainingRoom.reflectionSource(style: input.style, textures: textures)
            input.scene.rootNode.insertChildNode(source, at: 0)
            return input
        }
    }

    private static func captureBake(scene: AngleTrainingScene, style: RoomStyle) -> Snapshot? {
        guard let room = scene.rootNode.childNode(withName: "reference_room", recursively: false) else { return nil }
        let textures = BakedTrainingRoom.ReflectionTextures(room: room)
        let centre = SCNVector3(0, scene.surfaceY + AngleSceneCalculator.ballRadius, 0)

        let bakeScene = SCNScene()
        bakeScene.background.contents = scene.background.contents
        bakeScene.lightingEnvironment.contents = scene.lightingEnvironment.contents
        bakeScene.lightingEnvironment.intensity = scene.lightingEnvironment.intensity
        bakeScene.lightingEnvironment.contentsTransform = scene.lightingEnvironment.contentsTransform
        var materialCopies: [ObjectIdentifier: SCNMaterial] = [:]
        let ballGroupCount = (scene.allBallNodes.count + 3) / 4
        func copyStaticNode(_ source: SCNNode) -> SCNNode {
            // Do not call clone on imported custom subclasses (FL-102).
            let copy = SCNNode()
            copy.name = source.name
            copy.transform = source.transform
            copy.pivot = source.pivot
            copy.opacity = source.opacity
            copy.isHidden = source.isHidden
            copy.castsShadow = source.castsShadow
            copy.renderingOrder = source.renderingOrder
            copy.categoryBitMask = source.categoryBitMask
            copy.light = source.light?.copy() as? SCNLight
            let marker = source as? PocketLeatherMarker
            if let geometry = marker?.unhighlightedGeometry ?? source.geometry {
                copy.geometry = geometry.copy() as? SCNGeometry
                copy.geometry?.materials = geometry.materials.map { material in
                    let id = ObjectIdentifier(material)
                    if let existing = materialCopies[id] { return existing }
                    let result = material.copy() as! SCNMaterial
                    if material.name == "TaiNi" {
                        // Match the approved rail preview, whose reflection probe
                        // was baked before the local rail/bed finish was applied.
                        if let lighting = scene.liveCloth, lighting.material === material {
                            lighting.restore(on: result)
                        }
                        MobileRailAppearance.remove(from: result)
                        // The approved brightness is a display mapping, not extra
                        // emitted light. Preserve the original reflection bake.
                        if var modifiers = result.shaderModifiers, let fragment = modifiers[.fragment] {
                            modifiers[.fragment] = fragment
                                .replacingOccurrences(of: MobileReferenceLighting.greenBedArgument, with: "")
                                .replacingOccurrences(of: MobileReferenceLighting.greenBedFragment, with: "")
                                .replacingOccurrences(of: MobileReferenceLighting.trainingBrightnessFragment, with: "")
                            result.shaderModifiers = modifiers
                        }
                        // Hiding ball geometry alone leaves their analytic shadows.
                        result.setValue(Data(count: ballGroupCount * 64) as NSData, forKey: "contactUniforms")
                        for group in 0..<ballGroupCount {
                            result.setValue(NSValue(scnMatrix4: SCNMatrix4()), forKey: "contactGroup\(group)")
                        }
                    }
                    materialCopies[id] = result
                    return result
                }
            }
            if marker == nil {
                for child in source.childNodes { copy.addChildNode(copyStaticNode(child)) }
            }
            return copy
        }
        let tableCopy = scene.tableNode.map(copyStaticNode)
        if let tableCopy { bakeScene.rootNode.addChildNode(tableCopy) }
        for light in scene.rootNode.childNodes where light.light != nil {
            bakeScene.rootNode.addChildNode(copyStaticNode(light))
        }

        let input = BakeInput(scene: bakeScene, table: tableCopy, centre: centre, style: style)
        return Snapshot(input: input, textures: textures)
    }

    static func bake(scene: AngleTrainingScene, style: RoomStyle,
                     device: MTLDevice? = MTLCreateSystemDefaultDevice()) -> RoomReflectionProbe? {
        guard let input = prepareBake(scene: scene, style: style) else { return nil }
        return bake(input: input, device: device)
    }

    private static func bake(input: BakeInput,
                             device: MTLDevice? = MTLCreateSystemDefaultDevice()) -> RoomReflectionProbe? {
        guard let device else { return nil }
        #if DEBUG
        let started = CACurrentMediaTime()
        #endif
        let (bakeScene, tableCopy, centre, style) = (input.scene, input.table, input.centre, input.style)
        let camera = SCNCamera()
        camera.fieldOfView = 90
        camera.projectionDirection = .vertical
        camera.zNear = 0.01
        camera.zFar = 50
        camera.wantsHDR = false
        camera.wantsExposureAdaptation = false
        let cameraNode = SCNNode()
        cameraNode.name = "roomReflectionProbeCamera"
        cameraNode.camera = camera
        cameraNode.position = centre
        bakeScene.rootNode.addChildNode(cameraNode)

        let renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = bakeScene
        renderer.pointOfView = cameraNode
        renderer.autoenablesDefaultLighting = false
        let size = CGSize(width: faceSize, height: faceSize)

        var faces: [Face] = []
        for basis in faceBases {
            let target = SCNVector3(centre.x + basis.forward.x, centre.y + basis.forward.y, centre.z + basis.forward.z)
            cameraNode.look(at: target, up: SCNVector3(basis.up.x, basis.up.y, basis.up.z), localFront: SCNVector3(0, 0, -1))
            let shot = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .none)
            guard let linear = linearPixels(of: shot, size: faceSize) else { return nil }
            faces.append(Face(forward: basis.forward, up: basis.up, size: faceSize, linear: linear))
        }
        // Floor under the table: one more downward face with the table hidden.
        tableCopy?.isHidden = true
        cameraNode.look(at: SCNVector3(centre.x, centre.y - 1, centre.z), up: SCNVector3(0, 0, 1), localFront: SCNVector3(0, 0, -1))
        let floorShot = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .none)
        guard let floorPixels = linearPixels(of: floorShot, size: faceSize) else { return nil }
        let floorRadiance = floorPixels.reduce(SIMD3<Float>.zero, +) / Float(floorPixels.count)
        #if DEBUG
        let rendered = CACurrentMediaTime()
        #endif
        let map = equirect(faces: faces)
        let sh = irradianceSH(equirect: map)
        #if DEBUG
        let projected = CACurrentMediaTime()
        #endif
        let probe = RoomReflectionProbe(linear: map, sh: sh, floorRadiance: floorRadiance, style: style, device: device)
        #if DEBUG
        let finished = CACurrentMediaTime()
        print(String(format: "[RoomReflectionProbe] baked %@ in %.1f ms (render %.1f, project %.1f, upload %.1f)",
                     style.rawValue, (finished - started) * 1000, (rendered - started) * 1000,
                     (projected - rendered) * 1000, (finished - projected) * 1000))
        #endif
        return probe
    }

    /// Decode an sRGB snapshot into linear RGB at exactly `size × size`.
    static func linearPixels(of image: UIImage, size: Int) -> [SIMD3<Float>]? {
        guard let cg = image.cgImage,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                                      bytesPerRow: size * 4, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .high
        context.draw(cg, in: CGRect(x: 0, y: 0, width: size, height: size))
        guard let data = context.data else { return nil }
        let bytes = data.bindMemory(to: UInt8.self, capacity: size * size * 4)
        var out = [SIMD3<Float>](repeating: .zero, count: size * size)
        for i in 0..<(size * size) {
            out[i] = SIMD3<Float>(srgbToLinear[Int(bytes[i * 4])],
                                  srgbToLinear[Int(bytes[i * 4 + 1])],
                                  srgbToLinear[Int(bytes[i * 4 + 2])])
        }
        return out
    }

    static let srgbToLinear: [Float] = (0..<256).map { i in
        let c = Float(i) / 255
        return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }
}
