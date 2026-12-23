import SceneKit
import UIKit

/// Offline Cycles diffuse illumination. Room assets are Y-up metres at import;
/// the USD-authored root conversion must be retained exactly once.
/// Only the selected style is loaded. No room light affects the table or balls.
enum BakedTrainingRoom {
    /// Owning asset generator: scripts/blender/build_training_rooms.py `walls`.
    /// XZ metres; asset dimensions are checked against these values in tests.
    static let roomLength: Float = 8
    static let roomWidth: Float = 6
    static let ceilingHeight: Float = 3.6
    static let cameraSafeHalfExtents = SIMD2<Float>(roomLength / 2 - 0.35, roomWidth / 2 - 0.35)
    private static let cacheLock = NSLock()
    private static var cached: (style: RoomStyle, node: SCNNode)?
    // Only the active pair of maps is retained. Cached rooms never own a second pair.
    private static var activeMaps: Lightmaps?

    private struct Lightmaps {
        let style: RoomStyle
        let light: RoomMainLight
        let perimeter: UIImage
        let floor: UIImage

        init(style: RoomStyle, light: RoomMainLight) {
            self.style = style
            self.light = light
            let prefix = style.rawValue + "_" + light.rawValue + "_"
            perimeter = texture(prefix + "perimeter")
            floor = texture(prefix + "floor")
        }
    }

    private static func texture(_ name: String) -> UIImage {
        guard let path = Bundle.main.path(forResource: name, ofType: "png"),
              let image = UIImage(contentsOfFile: path) else {
            preconditionFailure("Missing baked room texture: \(name)")
        }
        return MobileReferenceLighting.roomRGBA(image)
    }

    // Called under cacheLock. A later clone must see the same selection as the live view.
    private static func maps(style: RoomStyle, light: RoomMainLight) -> Lightmaps {
        if let maps = activeMaps, maps.style == style, maps.light == light { return maps }
        let maps = Lightmaps(style: style, light: light)
        activeMaps = maps
        if let cached, cached.style == style { apply(maps, to: cached.node) }
        else { cached = nil }
        return maps
    }

    static func setMainLight(_ light: RoomMainLight, style: RoomStyle, in room: SCNNode) {
        cacheLock.lock()
        let textures = maps(style: style, light: light)
        cacheLock.unlock()
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        apply(textures, to: room)
        SCNTransaction.commit()
    }

    private static func apply(_ maps: Lightmaps, to room: SCNNode) {
        for (name, image) in [("room_perimeter", maps.perimeter), ("room_floor", maps.floor)] {
            room.childNode(withName: name, recursively: false)?.enumerateChildNodes { node, _ in
                node.geometry?.firstMaterial?.diffuse.contents = image
            }
        }
        let bright = maps.light == .on
        let ceiling = room.childNode(withName: "room_ceiling", recursively: false)
        ceiling?.geometry?.firstMaterial?.multiply.contents = UIColor(white: bright ? 1 : 0.61, alpha: 1)
        let printLight = UIColor(white: bright ? 0.65 : 0.46, alpha: 1)
        room.childNode(withName: "room_posters", recursively: false)?.enumerateChildNodes { node, _ in
            node.geometry?.firstMaterial?.multiply.contents = printLight
        }
    }

    static func resetCache() {
        cacheLock.lock(); defer { cacheLock.unlock() }
        cached = nil
        activeMaps = nil
    }

    static func make(style: RoomStyle, mainLight: RoomMainLight = .selected()) -> SCNNode {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        let textures = maps(style: style, light: mainLight)
        if cached == nil {
            let prototype = load(style: style)
            apply(textures, to: prototype)
            cached = (style, prototype)
        }
        let copy = cached!.node.clone()
        // SceneKit clone shares geometry/materials. Isolate per-scene output
        // mapping and future edits while retaining immutable decoded images.
        copy.enumerateChildNodes { node, _ in
            guard let original = node.geometry,
                  let geometry = original.copy() as? SCNGeometry else { return }
            // SCNText.copy drops its string on the current SceneKit runtime.
            if let text = original as? SCNText, let copiedText = geometry as? SCNText {
                copiedText.string = text.string
                copiedText.font = text.font
                copiedText.flatness = text.flatness
                copiedText.extrusionDepth = text.extrusionDepth
            }
            geometry.materials = geometry.materials.map { $0.copy() as! SCNMaterial }
            node.geometry = geometry
        }
        return copy
    }

    /// Only these two immutable images are common to the display and the calibrated room.
    /// Never copy a live floor material into a probe after its diffuse map has changed.
    struct ReflectionTextures {
        let ceiling: UIImage?
        let carpet: UIImage?

        init(room: SCNNode) {
            var atlas: UIImage?
            room.childNode(withName: "room_floor", recursively: false)?.enumerateChildNodes { node, _ in
                let pattern = node.geometry?.firstMaterial?.value(forKey: "roomCarpetAtlas") as? SCNMaterialProperty
                if let image = pattern?.contents as? UIImage { atlas = image }
            }
            let top = room.childNode(withName: "room_ceiling", recursively: false)
            self.ceiling = top?.geometry?.firstMaterial?.diffuse.contents as? UIImage
            self.carpet = atlas
        }
    }

    /// Called only on a probe cache miss. The original meshes and materials never enter the display cache.
    static func reflectionSource(style: RoomStyle, textures: ReflectionTextures) -> SCNNode {
        let room = load(style: style, reflectionTextures: textures)
        // Preserve the previous capture's material-copy semantics. SceneKit can reset
        // sampler anisotropy on copy, which affects the floor at grazing angles.
        room.enumerateChildNodes { node, _ in
            guard let geometry = node.geometry else { return }
            geometry.materials = geometry.materials.map { $0.copy() as! SCNMaterial }
        }
        return room
    }

    private static func load(style: RoomStyle, reflectionTextures: ReflectionTextures? = nil) -> SCNNode {
        let forReflection = reflectionTextures != nil
        let room = SCNNode()
        room.name = "reference_room"
        for part in ["perimeter", "floor"] {
            let model = part == "perimeter" && !forReflection ? "shell" : part
            let stem = "Room_\(style.rawValue)_\(model)"
            guard let url = Bundle.main.url(forResource: stem, withExtension: "usdz") else {
                preconditionFailure("Missing baked room asset: \(stem)")
            }
            let asset: SCNScene
            do { asset = try SCNScene(url: url, options: nil) }
            catch { preconditionFailure("Invalid room USDZ \(stem): \(error)") }
            let container = SCNNode()
            container.name = "room_" + part
            container.transform = asset.rootNode.transform
            for child in asset.rootNode.childNodes { container.addChildNode(child.clone()) }
            room.addChildNode(container)
            let material = SCNMaterial()
            material.name = stem + "_baked"
            material.lightingModel = .constant
            if forReflection { material.diffuse.contents = texture(style.rawValue + "_" + part) }
            material.diffuse.minificationFilter = .linear
            material.diffuse.magnificationFilter = .linear
            material.diffuse.mipFilter = .linear
            material.diffuse.maxAnisotropy = 4
            if part == "floor" {
                material.multiply.contents = MobileReferenceLighting.roomTexture("TrainingCarpet")
                // Separate physical yarn scale from the full-floor motif atlas.
                let yarnTile: Float = 0.20
                material.multiply.contentsTransform = SCNMatrix4MakeScale(roomLength / yarnTile, roomWidth / yarnTile, 1)
                material.multiply.wrapS = .mirror; material.multiply.wrapT = .mirror
                material.multiply.minificationFilter = .linear
                material.multiply.mipFilter = .linear
                material.multiply.maxAnisotropy = 16
                let atlas = reflectionTextures?.carpet ?? texture("Carpet_" + style.rawValue)
                let pattern = SCNMaterialProperty(contents: atlas)
                pattern.minificationFilter = .linear
                pattern.magnificationFilter = .linear
                pattern.mipFilter = .linear
                pattern.maxAnisotropy = 16
                material.setValue(pattern, forKey: "roomCarpetAtlas")
                // Yarn contributes local occlusion only; the bake owns room illumination and shadow.
                material.shaderModifiers = [.surface: """
                #pragma arguments
                texture2d<float> roomCarpetAtlas;
                #pragma body
                // Recenter the dark swatch around neutral modulation, retaining yarn
                // valleys instead of clipping most samples into a narrow gray band.
                _surface.multiply.rgb = clamp(float3(1.0)+2.4*(sqrt(max(_surface.multiply.rgb,float3(0.0)))-float3(0.32)),float3(0.50),float3(1.50));
                """ + carpetPattern(style: style)]
            }
            container.enumerateChildNodes { node, _ in
                node.castsShadow = false
                precondition(node.light == nil && node.camera == nil, "Room export contains runtime light/camera")
                guard node.geometry != nil else { return }
                if part == "floor" { node.renderingOrder = -10 }
                node.geometry?.materials = [material]
            }
        }
        room.addChildNode(makeCeiling(style: style, texture: reflectionTextures?.ceiling))
        room.addChildNode(makePosters(style: style, forReflection: forReflection))
        return room
    }

    /// Interior-only closure: the back face is culled for cameras above the room.
    /// A single textured surface avoids overhead boxes occluding training views.
    /// The existing room cache owns the texture; the reflection probe sees it too.
    private static func makeCeiling(style: RoomStyle, texture: UIImage?) -> SCNNode {
        // Extend 1 cm into each wall to close the wall-top bevel without a light leak.
        let plane = SCNPlane(width: CGFloat(roomLength + 0.02), height: CGFloat(roomWidth + 0.02))
        let material = SCNMaterial()
        material.name = "room_ceiling_" + style.rawValue
        material.lightingModel = .constant
        material.diffuse.contents = texture ?? ceilingTexture(style: style)
        material.diffuse.minificationFilter = .linear
        material.diffuse.magnificationFilter = .linear
        material.diffuse.mipFilter = .linear
        material.diffuse.maxAnisotropy = 8
        material.isDoubleSided = false
        material.cullMode = .back
        plane.materials = [material]
        let node = SCNNode(geometry: plane)
        node.name = "room_ceiling"
        node.position.y = ceilingHeight
        // SCNPlane +Z normal becomes world -Y; X spans length, local Y spans Z.
        node.eulerAngles.x = .pi / 2
        node.castsShadow = false
        return node
    }

    /// Authored diffuse finish, matching the room's constant baked-material path.
    /// Dimensions below are metres. No emissive strips or additional lights.
    private static func ceilingTexture(style: RoomStyle) -> UIImage {
        let pixelsPerMetre: CGFloat = 192
        let length = CGFloat(roomLength), width = CGFloat(roomWidth)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1; format.opaque = true
        let size = CGSize(width: length * pixelsPerMetre, height: width * pixelsPerMetre)
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            let c = renderer.cgContext
            c.scaleBy(x: pixelsPerMetre, y: pixelsPerMetre)
            let bounds = CGRect(x: 0, y: 0, width: length, height: width)
            func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> UIColor {
                UIColor(red: r, green: g, blue: b, alpha: 1)
            }
            func fill(_ rect: CGRect, _ color: UIColor) {
                c.setFillColor(color.cgColor); c.fill(rect)
            }
            func frame(_ inset: CGFloat, _ thickness: CGFloat, _ color: UIColor) {
                c.setStrokeColor(color.cgColor); c.setLineWidth(thickness)
                c.stroke(bounds.insetBy(dx: inset + thickness/2, dy: inset + thickness/2))
            }
            let base: UIColor, edge: UIColor, timber: UIColor
            switch style {
            case .tournament:
                base = color(0.34, 0.36, 0.38); edge = color(0.19, 0.21, 0.23)
                timber = edge
            case .walnut:
                base = color(0.53, 0.49, 0.42); edge = color(0.31, 0.28, 0.23)
                timber = color(0.29, 0.205, 0.135)
            case .eastern:
                base = color(0.46, 0.45, 0.41); edge = color(0.27, 0.26, 0.23)
                timber = color(0.20, 0.16, 0.12)
            }
            fill(bounds, base)
            // Soft room-scale falloff keeps the ceiling readable without a flat fill.
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: [base.cgColor, edge.cgColor] as CFArray, locations: [0, 1])!
            let center = CGPoint(x: length/2, y: width/2)
            c.drawRadialGradient(gradient, startCenter: center, startRadius: 0.5,
                endCenter: center, endRadius: hypot(length, width)/2, options: .drawsAfterEndLocation)

            switch style {
            case .tournament:
                // Large acoustic panels follow the one-metre wall-panel rhythm.
                c.setLineWidth(0.008)
                c.setStrokeColor(UIColor(white: 0.08, alpha: 0.45).cgColor)
                for x in 1..<Int(length) {
                    c.move(to: CGPoint(x: CGFloat(x), y: 0.12))
                    c.addLine(to: CGPoint(x: CGFloat(x), y: width - 0.12))
                }
                for z in 1..<Int(width) {
                    c.move(to: CGPoint(x: 0.12, y: CGFloat(z)))
                    c.addLine(to: CGPoint(x: length - 0.12, y: CGFloat(z)))
                }
                c.strokePath()
                frame(0, 0.12, edge)
            case .walnut:
                // Warm plaster, a walnut perimeter and three slender longitudinal battens.
                frame(0, 0.28, timber)
                for index in 1...3 {
                    let z = CGFloat(index) * width / 4
                    fill(CGRect(x: 0.28, y: z - 0.035, width: length - 0.56, height: 0.07), timber)
                    fill(CGRect(x: 0.28, y: z + 0.035, width: length - 0.56, height: 0.018),
                         UIColor(white: 0, alpha: 0.14))
                }
                frame(0.28, 0.018, color(0.39, 0.30, 0.21))
            case .eastern:
                // Quiet central field framed by dark timber and a sparse perimeter lattice.
                frame(0, 0.12, timber)
                frame(0.46, 0.075, timber)
                frame(0.64, 0.025, timber)
                for index in 1..<Int(length / 0.25) {
                    let x = CGFloat(index) * 0.25
                    for z in [CGFloat(0.12), width - 0.46] {
                        fill(CGRect(x: x, y: z, width: 0.025, height: 0.34), timber)
                    }
                }
                for index in 2..<Int(width / 0.25) - 1 {
                    let z = CGFloat(index) * 0.25
                    for x in [CGFloat(0.12), length - 0.46] {
                        fill(CGRect(x: x, y: z, width: 0.34, height: 0.025), timber)
                    }
                }
            }
            // Deterministic fine mineral/wood grain; mip filtering removes it at distance.
            var random: UInt32 = 0xCEA11
            for _ in 0..<28_000 {
                random = 1664525 &* random &+ 1013904223
                let x = CGFloat(random & 65535) / 65535 * length
                random = 1664525 &* random &+ 1013904223
                let z = CGFloat(random & 65535) / 65535 * width
                let onWood = style != .tournament && (x < 0.28 || x > length - 0.28 || z < 0.28 || z > width - 0.28)
                fill(CGRect(x: x, y: z, width: onWood ? 0.05 : 0.004, height: 0.004),
                     UIColor(white: random & 1 == 0 ? 0 : 1, alpha: onWood ? 0.035 : 0.018))
            }
            // The narrow wall junction is architectural occlusion, not a second light source.
            frame(0, 0.025, UIColor(white: 0.04, alpha: 0.65))
        }
    }

    /// Replace the bake's uniform carpet albedo while retaining its illumination.
    /// Each room has its own full-floor atlas; the original fine yarn stays independent.
    private static func carpetPattern(style: RoomStyle) -> String {
        let bakedAlbedo = style == .tournament
            ? "float3(0.075, 0.077, 0.078)" : "float3(0.11, 0.103, 0.088)"
        // The approved motifs were oversized in room views: halve their physical repeat.
        let repeatScale: String
        switch style {
        case .tournament: repeatScale = "float2(2.0)"
        case .walnut: repeatScale = "float2(4.0)"
        case .eastern: repeatScale = "float2(1.0)"
        }
        let mipBias = style == .tournament ? "0.0" : "1.0"
        let yarnStrength = "1.0"
        // Repeating motifs were authored for the previous 10 x 8 m floor.
        // Preserve their physical size and centre; the eastern border fits the room.
        let atlasUV = style == .eastern ? "_surface.diffuseTexcoord"
            : "((_surface.diffuseTexcoord-float2(0.5))*float2(\(roomLength / 10),\(roomWidth / 8))+float2(0.5))"
        return """

        // roomCarpetPattern: keep the yarn-only prefix available for visual comparisons.
        constexpr sampler carpetSampler(coord::normalized, address::mirrored_repeat,
                                         filter::linear, mip_filter::linear, max_anisotropy(16));
        float3 carpetAlbedo = roomCarpetAtlas.sample(carpetSampler,
            \(atlasUV) * \(repeatScale), bias(\(mipBias))).rgb;
        // Keep the accepted yarn relief independent of each room's macro motif.
        _surface.multiply.rgb = mix(float3(1.0), _surface.multiply.rgb, \(yarnStrength));
        _surface.diffuse.rgb *= carpetAlbedo / \(bakedAlbedo);
        """
    }

    /// Wall placement follows build_training_rooms.py in App Y-up metres.
    /// Prints sit in front of the existing inlays; the baked room stays intact.
    private static func artwork(for theme: String) -> (asset: String, title: CueLanguage.Key, detail: CueLanguage.Key) {
        switch theme {
        case "practice": ("coverPlanFullskill", .roomPractice, .roomPracticeDetail)
        case "calm": ("coverPracticeAimingMethods", .roomCalm, .roomCalmDetail)
        case "again": ("coverPracticeBallFeel", .roomAgain, .roomAgainDetail)
        case "control": ("coverPracticeSpinAndEnglish", .roomControl, .roomControlDetail)
        case "enjoy": ("coverPracticeFreePlay", .roomEnjoy, .roomEnjoyDetail)
        case "angle": ("coverPracticeBankShot", .roomAngle, .roomAngleDetail)
        case "route": ("coverPracticeDiamond", .roomRoute, .roomRouteDetail)
        default: ("coverPracticePlanThree", .roomNext, .roomNextDetail)
        }
    }

    // The cache and its material/geometry source always stay in the original language.
    // Only touch the copied SCNText on a room instance. Keep the original left/top
    // anchor and recalculate its scale using the same width budget as makePosters.
    static func updatePosterText(in room: SCNNode, language: CueLanguage) {
        guard let gallery = room.childNode(withName: "room_posters", recursively: false) else { return }
        for poster in gallery.childNodes {
            guard let name = poster.name, name.hasPrefix("room_poster_"),
                  let image = poster.childNode(withName: "poster_print", recursively: false)?.geometry as? SCNPlane
            else { continue }
            let theme = String(name.dropFirst("room_poster_".count))
            let keys = artwork(for: theme)
            let portrait = theme != "practice" && theme != "calm"
            #if DEBUG
            let display = language.presentationLanguage(requiring: [keys.title, keys.detail])
            #else
            let display = language
            #endif
            for key in [keys.title, keys.detail] {
                guard let node = poster.childNode(withName: key.rawValue, recursively: false),
                      let text = node.geometry as? SCNText else { continue }
                text.string = display.text(key)
                fitPosterLabel(node, text: text, portrait: portrait, imageWidth: image.width, title: key == keys.title)
            }
        }
    }

    private static func fitPosterLabel(_ node: SCNNode, text: SCNText, portrait: Bool,
                                       imageWidth: CGFloat, title: Bool) {
        let width: CGFloat = portrait ? 0.64 : 1.30
        let left = -width / 2 + (portrait ? 0.052 : imageWidth + 0.079)
        let maxWidth = width / 2 - left - 0.037
        let size: CGFloat = title ? (portrait ? 0.057 : 0.079) : (portrait ? 0.032 : 0.035)
        let top: CGFloat = title ? (portrait ? -0.056 : 0.19) : (portrait ? -0.21 : -0.069)
        let bounds = text.boundingBox
        let scale = min(Float(size) / 100, Float(maxWidth) / max(bounds.max.x - bounds.min.x, 0.001))
        node.scale = SCNVector3(scale, scale, scale)
        node.position = SCNVector3(Float(left) - bounds.min.x * scale,
                                   Float(top) - bounds.max.y * scale, 0.002)
    }

    /// Print the small signature onto the stock once per format, without extra 3D text or draws.
    private static func signedPaper(style: RoomStyle, color: UIColor, portrait: Bool,
                                    width: CGFloat, height: CGFloat) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let size = CGSize(width: width * 800, height: height * 800)
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let bounds = CGRect(origin: .zero, size: size)
            color.setFill()
            context.fill(bounds)
            let brass = UIColor(red: 0.64, green: 0.51, blue: 0.31, alpha: 1)
            brass.setFill()
            brass.setStroke()
            context.cgContext.setLineWidth(6)
            context.cgContext.stroke(bounds)
            if portrait { context.fill(CGRect(x: 0.052 * 800, y: 502, width: 83, height: 5)) }
            let ink = style == .tournament
                ? UIColor(red: 0.57, green: 0.78, blue: 0.65, alpha: 1)
                : UIColor(red: 0.10, green: 0.34, blue: 0.22, alpha: 1)
            let font = UIFont.systemFont(ofSize: 26, weight: .medium)
            let rounded = font.fontDescriptor.withDesign(.rounded) ?? font.fontDescriptor
            let word = NSAttributedString(string: "CuePhys", attributes: [
                .font: UIFont(descriptor: rounded, size: font.pointSize), .foregroundColor: ink, .kern: 0.6
            ])
            // The mark has transparent padding. Align its visible ink over the word.
            let inset: CGFloat = 0.034 * 800
            let wordSize = word.size()
            let wordRect = CGRect(x: size.width - inset - wordSize.width,
                                  y: size.height - inset - wordSize.height,
                                  width: wordSize.width, height: wordSize.height)
            let logo = UIImage(named: "BrandLogoMark")?.withTintColor(ink, renderingMode: .alwaysOriginal)
            logo?.draw(in: CGRect(x: wordRect.midX - 32, y: wordRect.minY - 59, width: 64, height: 64))
            word.draw(at: wordRect.origin)
        }
    }

    private static func makePosters(style: RoomStyle, forReflection: Bool) -> SCNNode {
        var stock: [Bool: UIImage] = [:]
        let gallery = SCNNode()
        gallery.name = "room_posters"
        let endX = roomLength / 2 - 0.113
        let sideZ = roomWidth / 2 - 0.078
        let portraitX = forReflection ? endX : roomLength / 2 - 0.078
        let placements: [(String, SCNVector3, Float, Bool)] = [
            ("practice", SCNVector3(endX, 1.7, -1.8), -.pi / 2, false),
            ("calm", SCNVector3(-endX, 1.7, -1.8), .pi / 2, false),
            ("again", SCNVector3(2.8, 1.72, -sideZ), 0, true),
            ("next", SCNVector3(-2.8, 1.72, sideZ), .pi, true),
            ("control", SCNVector3(portraitX, 1.72, 0), -.pi / 2, true),
            ("enjoy", SCNVector3(-portraitX, 1.72, 0), .pi / 2, true),
            ("angle", SCNVector3(1.6, 1.72, -sideZ), 0, true),
            ("route", SCNVector3(-1.6, 1.72, sideZ), .pi, true)
        ]
        for (theme, position, yaw, portrait) in placements {
            let printNode = SCNNode()
            printNode.name = "room_poster_" + theme
            printNode.position = position
            printNode.eulerAngles.y = yaw
            let width: CGFloat = portrait ? 0.64 : 1.30
            let height: CGFloat = portrait ? 0.96 : 0.65
            if portrait && forReflection {
                let frame = SCNBox(width: width + 0.05, height: height + 0.05,
                                   length: 0.036, chamferRadius: 0.004)
                let finish = SCNMaterial()
                finish.name = "poster_frame_" + style.rawValue
                finish.lightingModel = .constant
                switch style {
                case .tournament: finish.diffuse.contents = UIColor(white: 0.065, alpha: 1)
                case .walnut: finish.diffuse.contents = UIColor(red: 0.17, green: 0.115, blue: 0.075, alpha: 1)
                case .eastern: finish.diffuse.contents = UIColor(red: 0.12, green: 0.095, blue: 0.07, alpha: 1)
                }
                frame.materials = [finish]
                let backing = SCNNode(geometry: frame)
                backing.position.z = -0.02
                backing.castsShadow = false
                printNode.addChildNode(backing)
            }
            // Reuse the card artwork itself; typography is separate scene geometry.
            let artwork = artwork(for: theme)
            guard let image = UIImage(named: artwork.asset) else {
                assertionFailure("Missing poster source: \(artwork.asset)")
                continue
            }
            let paperColor: UIColor
            let inkColor: UIColor
            switch style {
            case .tournament:
                paperColor = UIColor(red: 0.12, green: 0.15, blue: 0.15, alpha: 1)
                inkColor = UIColor(white: 0.90, alpha: 1)
            case .walnut:
                paperColor = UIColor(red: 0.82, green: 0.78, blue: 0.70, alpha: 1)
                inkColor = UIColor(red: 0.20, green: 0.18, blue: 0.14, alpha: 1)
            case .eastern:
                paperColor = UIColor(red: 0.87, green: 0.86, blue: 0.81, alpha: 1)
                inkColor = UIColor(red: 0.18, green: 0.22, blue: 0.20, alpha: 1)
            }
            let paper = SCNPlane(width: width, height: height)
            let paperMaterial = SCNMaterial()
            paperMaterial.lightingModel = .constant
            let aspect = image.size.width / image.size.height
            let inset: CGFloat = forReflection ? 0 : 0.034
            let imageWidth = portrait ? width - 2 * inset : (height - 2 * inset) * aspect
            let imageHeight = imageWidth / aspect
            if forReflection {
                paperMaterial.diffuse.contents = paperColor
            } else {
                if stock[portrait] == nil {
                    stock[portrait] = signedPaper(style: style, color: paperColor, portrait: portrait,
                                                   width: width, height: height)
                }
                paperMaterial.diffuse.contents = stock[portrait]
                paperMaterial.diffuse.mipFilter = .linear
                paperMaterial.diffuse.maxAnisotropy = 8
            }
            paperMaterial.multiply.contents = UIColor(white: 0.65, alpha: 1)
            paper.materials = [paperMaterial]
            let paperNode = SCNNode(geometry: paper)
            paperNode.castsShadow = false
            printNode.addChildNode(paperNode)

            let plane = SCNPlane(width: imageWidth, height: imageHeight)
            let material = SCNMaterial()
            material.name = "Poster_" + style.rawValue + "_" + theme
            material.lightingModel = .constant
            material.diffuse.contents = image
            material.multiply.contents = UIColor(white: 0.65, alpha: 1)
            material.diffuse.minificationFilter = .linear
            material.diffuse.magnificationFilter = .linear
            material.diffuse.mipFilter = .linear
            material.diffuse.maxAnisotropy = 8
            plane.materials = [material]
            let face = SCNNode(geometry: plane)
            face.name = "poster_print"
            face.position = SCNVector3(portrait ? 0 : Float((imageWidth - width) / 2 + inset),
                                      portrait ? Float((height - imageHeight) / 2 - inset) : 0, 0.001)
            face.castsShadow = false
            printNode.addChildNode(face)

            func label(_ key: CueLanguage.Key, weight: UIFont.Weight) {
                let text = SCNText(string: CueLanguage.simplified.text(key), extrusionDepth: 0)
                text.font = UIFont.systemFont(ofSize: 100, weight: weight)
                text.flatness = 0.1
                let ink = SCNMaterial()
                ink.lightingModel = .constant
                ink.diffuse.contents = inkColor
                ink.multiply.contents = UIColor(white: 0.65, alpha: 1)
                text.materials = [ink]
                let node = SCNNode(geometry: text)
                node.name = key.rawValue
                fitPosterLabel(node, text: text, portrait: portrait, imageWidth: imageWidth, title: key == artwork.title)
                node.castsShadow = false
                printNode.addChildNode(node)
            }
            // The original static probe copied SCNText without its string. Keep that
            // calibration independent of both the display language and printed signature.
            if !forReflection {
                label(artwork.title, weight: .medium)
                label(artwork.detail, weight: .regular)
            }
            gallery.addChildNode(printNode)
        }
        return gallery
    }
}

// MARK: - Four-panel pendant

extension BakedTrainingRoom {
    // CPU hit tests use the original vertices, even when the GPU culls the fixture.
    static let fixtureCategory = 1 << 23
    static let fixtureName = "room_table_fixture"

    /// Only display rooms get this node. Keep it out of the room prototype, the
    /// calibrated reflection source, and the temporary top-down scene.
    static func setFixtureVisible(_ visible: Bool, in room: SCNNode) {
        if let node = room.childNode(withName: fixtureName, recursively: false) {
            if node.isHidden == visible { node.isHidden = !visible }
        } else if visible {
            let node = SCNNode(geometry: fixtureGeometry)
            node.name = fixtureName
            node.categoryBitMask = fixtureCategory
            node.castsShadow = false
            room.addChildNode(node)
        }
    }

    // Swift initializes this once on first 3D use. Share the immutable buffers
    // across rooms; hiding or replacing a room only touches its own node.
    private static let fixtureGeometry: SCNGeometry = {
        var mesh = PendantMesh()
        mesh.build()
        return mesh.geometry()
    }()

    /// Y-up metres. Retain the approved 2.36 × 1.00 m outline and four recessed
    /// diffusers. Combine the narrow trim, suspension and panels into one draw.
    private struct PendantMesh {
        private var points = [SCNVector3]()
        private var colors = [SIMD4<Float>]()
        private var uv = [CGPoint]()
        private var indices = [UInt16]()
        private let bottom: Float = 2.27 - 0.12

        private mutating func vertex(_ x: Float, _ y: Float, _ z: Float, _ color: SIMD4<Float>,
                                     _ st: CGPoint = CGPoint(x: -1, y: -1)) {
            points.append(SCNVector3(x, y, z))
            colors.append(color)
            uv.append(st)
        }

        // The lower lip turns inward to meet the recessed diffuser plate.
        // Circular cable sections use the same perimeter without straight spans.
        private mutating func strip(width: Float, depth: Float, radius: Float, x: Float = 0, z: Float = 0,
                                    from: Float, to: Float, color: SIMD4<Float>, cap: Bool = false,
                                    lip: Float = 0) {
            let start = UInt16(points.count)
            let circular = width == 2 * radius && depth == width
            let steps = circular ? 2 : 4
            for corner in 0..<4 {
                let cx = x + (corner == 0 || corner == 3 ? 1 : -1) * (width / 2 - radius)
                let cz = z + (corner < 2 ? 1 : -1) * (depth / 2 - radius)
                for k in 0..<(circular ? steps : steps + 1) {
                    let a = Float(corner * steps + k) * .pi / Float(2 * steps)
                    let px = cx + radius * cos(a), pz = cz + radius * sin(a)
                    let shade = 0.83 + 0.17 * cos(a - 0.65)
                    let tint = color * SIMD4(shade, shade, shade, 1)
                    vertex(px, from, pz, tint)
                    vertex(px - lip * cos(a), to, pz - lip * sin(a), tint)
                }
            }
            let end = UInt16(points.count)
            for i in stride(from: start, to: end, by: 2) {
                let j = i + 2 == end ? start : i + 2
                indices += [i, i+1, j, j, i+1, j+1]
                if cap && i != start && j != start { indices += [start, i, j] }
            }
        }

        mutating func build() {
            let graphite = SIMD4<Float>(0.032, 0.039, 0.048, 1)
            let inset = SIMD4<Float>(0.009, 0.011, 0.013, 1)
            let metal = SIMD4<Float>(0.22, 0.24, 0.25, 1)
            let y = bottom
            strip(width: 2.36, depth: 1, radius: 0.046, from: y, to: y, color: graphite, lip: 0.036)
            strip(width: 2.288, depth: 0.928, radius: 0.010, from: y, to: y+0.013, color: inset)
            strip(width: 2.36, depth: 1, radius: 0.046, from: y, to: y+0.010, color: graphite)
            strip(width: 2.351, depth: 0.991, radius: 0.0415, from: y+0.010, to: y+0.013, color: inset)
            strip(width: 2.358, depth: 0.998, radius: 0.045, from: y+0.013, to: y+0.015, color: graphite, cap: true)
            strip(width: 2.36, depth: 1, radius: 0.046, from: y+0.015, to: y+0.057, color: graphite)
            strip(width: 2.358, depth: 0.998, radius: 0.045, from: y+0.057, to: y+0.059, color: metal)
            strip(width: 2.351, depth: 0.991, radius: 0.0415, from: y+0.059, to: y+0.065, color: inset)

            for sx: Float in [-1, 1] {
                for sz: Float in [-1, 1] {
                    // Flush inlay on each long rail. Only its front is visible.
                    let mark = UInt16(points.count)
                    let jade = SIMD4<Float>(0.08, 0.37, 0.23, 1)
                    for dx: Float in [-0.00475, 0.00475] {
                        vertex(sx*0.91 + dx, y+0.019, sz*0.5008, jade)
                        vertex(sx*0.91 + dx, y+0.053, sz*0.5008, jade)
                    }
                    indices += [mark, mark+2, mark+1, mark+1, mark+2, mark+3]

                    let x = sx * 0.58, z = sz * 0.24
                    let base = UInt16(points.count)
                    for u: Float in [0, 1] {
                        for v: Float in [0, 1] {
                            vertex(x+(u-0.5)*1.104, y+0.010, z+(v-0.5)*0.424,
                                   SIMD4(0.768, 0.807, 0.799, 1), CGPoint(x: CGFloat(u), y: CGFloat(v)))
                        }
                    }
                    indices += [base, base+2, base+1, base+1, base+2, base+3]

                    let top = BakedTrainingRoom.ceilingHeight
                    for (lo, hi, radius, tint) in [
                        (y+0.065, y+0.076, Float(0.023), metal),
                        (y+0.076, y+0.108, 0.014, graphite),
                        (y+0.108, top-0.063, 0.00215, graphite),
                        (top-0.063, top-0.043, 0.011, metal),
                        (top-0.043, top-0.036, 0.022, graphite),
                        (top-0.036, top, 0.047, graphite)
                    ] {
                        strip(width: 2*radius, depth: 2*radius, radius: radius, x: sx*0.844, z: sz*0.391,
                              from: lo, to: hi, color: tint, cap: radius > 0.01)
                    }
                }
            }
            // The top of the power lead shares a ceiling fitting.
            strip(width: 0.0084, depth: 0.0084, radius: 0.0042, x: 0.806, z: -0.391,
                  from: y+0.065, to: BakedTrainingRoom.ceilingHeight-0.036, color: inset)
        }

        func geometry() -> SCNGeometry {
            let color = SCNGeometrySource(data: colors.withUnsafeBytes { Data($0) }, semantic: .color,
                vectorCount: colors.count, usesFloatComponents: true, componentsPerVector: 4,
                bytesPerComponent: 4, dataOffset: 0, dataStride: MemoryLayout<SIMD4<Float>>.stride)
            let mesh = SCNGeometry(sources: [SCNGeometrySource(vertices: points), color,
                                            SCNGeometrySource(textureCoordinates: uv)],
                                   elements: [SCNGeometryElement(indices: indices, primitiveType: .triangles)])
            let material = SCNMaterial()
            material.name = "pendant_finish"
            material.lightingModel = .constant
            material.isDoubleSided = true
            // Cull from the actual rendering camera, including in-flight poses,
            // orthographic previews and alternate renderers. No per-frame CPU work.
            material.shaderModifiers = [
                .geometry: """
                #pragma body
                if (scn_frame.projectionTransform[3].w != 0.0 ||
                    scn_frame.inverseViewTransform[3].y >= \(bottom - 0.05)) {
                    _geometry.position.xyz = float3(0.0);
                }
                """,
                .surface: """
                #pragma body
                if (_surface.diffuseTexcoord.x >= 0.0) {
                    float2 edge = abs(_surface.diffuseTexcoord * 2.0 - 1.0);
                    _surface.diffuse.rgb *= 1.0 - 0.075 * pow(edge.x, 10.0) - 0.10 * pow(edge.y, 7.0);
                }
                """
            ]
            mesh.materials = [material]
            return mesh
        }
    }
}
