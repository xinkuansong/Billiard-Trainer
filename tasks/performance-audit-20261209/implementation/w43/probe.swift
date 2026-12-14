
// Diagnostic-only. Counters cover the active gesture. Do not request an extra update.
import CryptoKit

@MainActor enum PaletteProbe43 {
    static var active = false
    static var requested = 0
    static var built = 0
    static func request() { if active { requested += 1 } }
    static func build() { if active { built += 1 } }
    private struct Formation { let toolsActive: Bool }
    private static func multiBallRoleTint(_ role: Int) -> Color {
        ROLE_EXPRESSION
    }

    @ViewBuilder private static func frozen(key: String, diameter: CGFloat, slotWidth: CGFloat?, slotHeight: CGFloat,
                             selected: Bool, planningRole: Int?, quantity: Int,
                             formation: Formation?, onTable: Bool, editablePalette: Bool) -> some View {
FROZEN_LABEL
    }

    private static func pixels<V: View>(_ view: V, scheme: ColorScheme) -> (Int, Int, Data)? {
        let renderer = ImageRenderer(content: view.padding(8).environment(\.colorScheme, scheme))
        renderer.scale = 2
        guard let image = renderer.cgImage else { return nil }
        let width = image.width, height = image.height
        guard width > 0 && height > 0 else { return nil }
        var bytes = Data(count: width * height * 4)
        let ok = bytes.withUnsafeMutableBytes { raw -> Bool in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let ctx = CGContext(data: raw.baseAddress, width: width, height: height,
                                      bitsPerComponent: 8, bytesPerRow: 4 * width,
                                      space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
            else { return false }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard ok && bytes.contains(where: { $0 != 0 }) else { return nil }
        return (width, height, bytes)
    }

    static func compare() -> [String: Any] {
        var samples = [[String: Any]]()
        for scheme in [ColorScheme.light, .dark] {
            for i in 0..<14 {
                let key = i == 0 ? "cueBall" : (i % 2 == 1 ? "_1" : "_9")
                let diameter: CGFloat = [36.0,34.0,30.0,25.0][i % 4]
                let slotWidth: CGFloat? = i % 3 == 1 ? 42 : nil
                let slotHeight: CGFloat = i % 3 == 0 ? 32 : 44
                let selected = i == 3 || i == 4
                let planningRole: Int? = (5...7).contains(i) ? i-5 : nil
                let quantity = i == 12 ? 4 : 0
                let formation = i >= 11 ? Formation(toolsActive: i == 13) : nil
                let onTable = i < 8 || i == 9
                let editablePalette = (9...10).contains(i)
                let old = frozen(key: key, diameter: diameter, slotWidth: slotWidth, slotHeight: slotHeight,
                    selected: selected, planningRole: planningRole, quantity: quantity, formation: formation,
                    onTable: onTable, editablePalette: editablePalette)
                let fresh = PaletteBallLabel(key: key, diameter: diameter, slotWidth: slotWidth, slotHeight: slotHeight,
                    selected: selected, planningRole: planningRole, quantity: quantity, faceOpacity: OPACITY_EXPRESSION).equatable()
                var r: [String: Any] = ["key":key,"case":i,"dark":scheme == .dark,"equal":false]
                if let a=pixels(old,scheme:scheme), let b=pixels(fresh,scheme:scheme) {
                    r["oldSize"]=[a.0,a.1]
                    r["newSize"]=[b.0,b.1]
                    r["oldSHA"]=Data(SHA256.hash(data:a.2)).base64EncodedString()
                    r["newSHA"]=Data(SHA256.hash(data:b.2)).base64EncodedString()
                    r["equal"] = a.0 == b.0 && a.1 == b.1 && a.2 == b.2
                }
                samples.append(r)
            }
        }
        return ["requested":requested,"built":built,"cases":samples]
    }
}
