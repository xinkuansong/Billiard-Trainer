import AppKit

// Render outside the phone recording so that the entire app remains visible.
let output = URL(fileURLWithPath: CommandLine.arguments[1])
for key in ["O", "A", "B", "C"] {
    let data = try Data(contentsOf: output.appendingPathComponent(key + ".json"))
    let frames = try JSONSerialization.jsonObject(with: data) as! [[String: Any]]
    func seconds(_ index: Int) -> String {
        let motion = frames[index]["motion"] as! [String: Any]
        return String(format: "%.2f", motion["duration"] as! Double)
    }
    let size = NSSize(width: 1080, height: 134)
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1080, pixelsHigh: 134, bitsPerSample: 8,
                                  samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                  colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSColor(srgbRed: 0.045, green: 0.11, blue: 0.12, alpha: 1).setFill()
    NSRect(origin: .zero, size: size).fill()
    let mint = NSColor(srgbRed: 0.47, green: 0.94, blue: 0.78, alpha: 1)
    func draw(_ text: String, _ x: CGFloat, _ font: NSFont, _ color: NSColor) {
        let style: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
        let s = text as NSString
        s.draw(at: NSPoint(x: x, y: (size.height - s.size(withAttributes: style).height)/2), withAttributes: style)
    }
    draw(key == "O" ? "当前版" : key + " 版", 50, .systemFont(ofSize: 48, weight: .semibold), mint)
    draw("俯身  " + seconds(1) + " 秒", 344, .monospacedDigitSystemFont(ofSize: 44, weight: .medium), .white)
    draw("起身  " + seconds(4) + " 秒", 731, .monospacedDigitSystemFont(ofSize: 44, weight: .medium), .white)
    NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent(key + ".png"))
}
