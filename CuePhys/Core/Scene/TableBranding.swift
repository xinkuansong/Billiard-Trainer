import SceneKit

/// Approved H rail wordmarks and V2 pocket logo/wordmark, clipped offline.
/// All positions are Plane_001 local Z-up metres; the loader owns axis/scale conversion.
/// Eight draw surfaces: one rail batch, six pickable pocket lockups and one cloth print.
enum TableBranding {
    static let nodePrefix = "cuephys_brand_"
    /// A separate surface so the cloth print stays visible in both top-down paths.
    static let clothNodeName = "cuephys_cloth_wordmark"
    private struct Asset: Decodable { let version: Int; let parts: [Part] }
    private struct Part: Decodable {
        let name: String
        let kind: String
        let vertices: [Float]
        let normals: [Float]
        let uv: [Float]
    }
    private static let pocketIndices = ["corner-11": 0, "corner11": 1,
        "corner-1-1": 2, "corner1-1": 3, "middle1": 4, "middle-1": 5]

    @discardableResult
    static func install(on table: SCNNode, referenceLighting: Bool) -> SCNNode? {
        if let node = table.childNode(withName: nodePrefix + "root", recursively: true) { return node }
        guard let parent = table.childNode(withName: "Plane_001", recursively: true),
              let file = Bundle.main.url(forResource: "TableBrandingMesh", withExtension: "json"),
              let mask = Bundle.main.url(forResource: "TableBrandingMask", withExtension: "png") else {
            NSLog("TableBranding: missing packaged mesh/mask or source node"); return nil
        }
        do {
            let asset = try JSONDecoder().decode(Asset.self, from: Data(contentsOf: file))
            guard asset.version == 1, asset.parts.count == 13 else { throw invalidAsset() }
            let root = SCNNode(); root.name = nodePrefix + "root"
            let rail = try makeNode(parts: asset.parts.filter { $0.kind == "rail" }, mask: mask, referenceLighting: referenceLighting)
            rail.name = nodePrefix + "rail"; root.addChildNode(rail)
            for part in asset.parts where part.kind == "pocket" {
                guard let index = pocketIndices[part.name] else { throw invalidAsset() }
                let pocket = try makeNode(parts: [part], mask: mask, referenceLighting: referenceLighting)
                pocket.name = nodePrefix + "pocket_" + String(index); root.addChildNode(pocket)
            }
            let clothParts = asset.parts.filter { $0.kind == "cloth" }
            guard clothParts.count == 1 else { throw invalidAsset() }
            let cloth = try makeNode(parts: clothParts, mask: mask, referenceLighting: referenceLighting)
            cloth.name = clothNodeName
            setInk(UIColor(red: 216 / 255, green: 184 / 255, blue: 106 / 255, alpha: 1), on: cloth)
            cloth.geometry?.firstMaterial?.transparency = 0.85
            parent.addChildNode(cloth)
            parent.addChildNode(root)
            apply(.standard, to: root)
            return root
        } catch {
            NSLog("TableBranding: cannot load approved decals: %@", String(describing: error)); return nil
        }
    }
    private static func invalidAsset() -> NSError {
        NSError(domain: "TableBranding", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid branding mesh"])
    }
    private static func makeNode(parts: [Part], mask: URL, referenceLighting: Bool) throws -> SCNNode {
        var positions: [SCNVector3] = [], normals: [SCNVector3] = [], uv: [CGPoint] = []
        for part in parts {
            guard !part.vertices.isEmpty, part.vertices.count % 9 == 0,
                  part.normals.count == part.vertices.count,
                  part.uv.count == part.vertices.count / 3 * 2,
                  (part.vertices + part.normals + part.uv).allSatisfy(\.isFinite) else { throw invalidAsset() }
            for i in stride(from: 0, to: part.vertices.count, by: 3) {
                positions.append(SCNVector3(part.vertices[i], part.vertices[i+1], part.vertices[i+2]))
                normals.append(SCNVector3(part.normals[i], part.normals[i+1], part.normals[i+2]))
            }
            for i in stride(from: 0, to: part.uv.count, by: 2) {
                uv.append(CGPoint(x: CGFloat(part.uv[i]), y: CGFloat(part.uv[i+1])))
            }
        }
        let geometry = SCNGeometry(sources: [.init(vertices: positions), .init(normals: normals), .init(textureCoordinates: uv)],
            elements: [SCNGeometryElement(indices: (0..<positions.count).map(Int32.init), primitiveType: .triangles)])
        let material = SCNMaterial(); material.name = nodePrefix + "ink"
        material.lightingModel = .lambert
        if referenceLighting { MobileReferenceLighting.applyPrintedInk(to: material) }
        material.metalness.contents = 0; material.roughness.contents = 0.8
        material.transparent.contents = mask; material.transparencyMode = .aOne
        material.transparent.wrapS = .clamp; material.transparent.wrapT = .clamp
        material.transparent.mipFilter = .linear; material.transparent.maxAnisotropy = 8
        material.writesToDepthBuffer = false
        geometry.materials = [material]
        let node = SCNNode(geometry: geometry)
        node.castsShadow = false; node.renderingOrder = 2
        return node
    }
    static func apply(_ style: TableStyle, to root: SCNNode) {
        root.enumerateChildNodes { node, _ in
            if let index = pocketIndex(of: node) {
                let marker = root.parent?.childNode(withName: "pocketMarker_\(index)", recursively: true) as? PocketLeatherMarker
                setInk(pocketInk(style, role: marker?.style ?? .original), on: node)
            } else {
                setInk(darkInk, on: node)
            }
        }
    }

    /// Role backgrounds take precedence over the table's original leather colour.
    /// Transient selection feedback keeps the ordinary ink stable.
    static func refreshPocketInk(for marker: PocketLeatherMarker, tableStyle: TableStyle) {
        var ancestor = marker.parent
        while let node = ancestor {
            if let root = node.childNode(withName: nodePrefix + "root", recursively: false),
               let pocket = root.childNode(withName: nodePrefix + "pocket_\(marker.pocketIndex)", recursively: false) {
                setInk(pocketInk(tableStyle, role: marker.style), on: pocket)
                return
            }
            ancestor = node.parent
        }
    }

    private static let darkInk = UIColor(red: 0.25, green: 0.22, blue: 0.18, alpha: 1)
    private static func pocketInk(_ style: TableStyle, role: PocketLeatherMarker.Style) -> UIColor {
        if role != .original && role != .target { return darkInk }
        switch style {
        case .standard, .ivory: return UIColor(red: 0.88, green: 0.84, blue: 0.74, alpha: 1)
        case .charcoal, .blossom: return UIColor(red: 26.0/255, green: 107.0/255, blue: 60.0/255, alpha: 1)
        case .walnut: return darkInk
        }
    }

    private static func setInk(_ color: UIColor, on node: SCNNode) {
        guard let material = node.geometry?.firstMaterial,
              !(material.diffuse.contents as? UIColor == color) else { return }
        let copy = material.copy() as! SCNMaterial
        copy.diffuse.contents = color
        node.geometry?.materials = [copy]
    }
    static func pocketIndex(of node: SCNNode) -> Int? {
        let prefix = nodePrefix + "pocket_"
        guard let name = node.name, name.hasPrefix(prefix), let index = Int(name.dropFirst(prefix.count)), (0..<6).contains(index) else { return nil }
        return index
    }
    static func setVisible(_ visible: Bool, in table: SCNNode?) {
        table?.childNode(withName: nodePrefix + "root", recursively: true)?.isHidden = !visible
    }
}
