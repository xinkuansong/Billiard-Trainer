import AppKit
let args = CommandLine.arguments
let output = args[1]
let files = Array(args.dropFirst(2))
let columns = 3, cellW = 560, cellH = 300
let rows = (files.count + columns - 1) / columns
let image = NSImage(size: NSSize(width: columns * cellW, height: rows * cellH))
image.lockFocus()
NSColor(calibratedWhite: 0.12, alpha: 1).setFill()
NSRect(x: 0, y: 0, width: columns * cellW, height: rows * cellH).fill()
for (i, file) in files.enumerated() {
    guard let source = NSImage(contentsOfFile: file) else { fatalError("Cannot decode " + file) }
    let x = CGFloat((i % columns) * cellW), y = CGFloat((rows - 1 - i / columns) * cellH)
    let scale = min(CGFloat(cellW - 8) / source.size.width, CGFloat(cellH - 30) / source.size.height)
    let size = NSSize(width: source.size.width * scale, height: source.size.height * scale)
    source.draw(in: NSRect(x: x + (CGFloat(cellW) - size.width) / 2, y: y + 27 + (CGFloat(cellH - 30) - size.height) / 2, width: size.width, height: size.height))
    let label = (file as NSString).lastPathComponent
    (label as NSString).draw(at: NSPoint(x: x + 8, y: y + 6), withAttributes: [.font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.white])
}
image.unlockFocus()
let bitmap = NSBitmapImageRep(data: image.tiffRepresentation!)!
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output))
