import AppKit
let root=URL(fileURLWithPath: CommandLine.arguments[1])
let manifest=try JSONSerialization.jsonObject(with:Data(contentsOf:root.appendingPathComponent("manifest.json"))) as! [[String:Any]]
let attachments=manifest.flatMap { $0["attachments"] as! [[String:Any]] }
let variants = [("最初版本", "A"), ("当前 · α0.70", "D"), ("稍透 · α0.62", "T62"), ("更透 · α0.54", "T54")]
let result = NSImage(size: NSSize(width: 1440, height: 780))
result.lockFocus()
NSColor.white.setFill(); NSRect(x: 0, y: 0, width: 1440, height: 780).fill()
for (row, number) in [4, 8, 13].enumerated() {
    for (column, variant) in variants.enumerated() {
        let attachment = attachments.first { ($0["suggestedHumanReadableName"] as! String).hasPrefix("ghost-\(number)-low-" + variant.1 + "_0_") }!
        let source = NSImage(contentsOf: root.appendingPathComponent(attachment["exportedFileName"] as! String))!
        let x = column * 360, y = (2 - row) * 260
        source.draw(in: NSRect(x: x, y: y, width: 360, height: 220), from: NSRect(x: 694, y: 292, width: 360, height: 220), operation: .copy, fraction: 1)
        ("\(variant.0) · \(number)号球" as NSString).draw(at: NSPoint(x: x + 16, y: y + 232), withAttributes: [.font: NSFont.systemFont(ofSize: 18), .foregroundColor: NSColor.black])
    }
}
result.unlockFocus()
let bitmap = NSBitmapImageRep(data: result.tiffRepresentation!)!
try bitmap.representation(using: .png, properties: [:])!.write(to: root.deletingLastPathComponent().appendingPathComponent("original-and-transparency.png"))
