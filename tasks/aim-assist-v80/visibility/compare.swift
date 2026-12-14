import AppKit
let root=URL(fileURLWithPath: CommandLine.arguments[1])
let manifest=try JSONSerialization.jsonObject(with:Data(contentsOf:root.appendingPathComponent("manifest.json"))) as! [[String:Any]]
let attachments=manifest.flatMap { $0["attachments"] as! [[String:Any]] }
let files=[("原版 A","A"),("仅调白 B","B"),("最终 C","C")].map { label, variant in
    (label, attachments.first { ($0["suggestedHumanReadableName"] as! String).hasPrefix("ghost-4-low-"+variant+"_0_") }!["exportedFileName"] as! String)
}
let result=NSImage(size:NSSize(width:1080,height:260))
result.lockFocus()
NSColor.white.setFill();NSRect(x:0,y:0,width:1080,height:260).fill()
for (i,item) in files.enumerated() {
 let img=NSImage(contentsOf:root.appendingPathComponent(item.1))!
 img.draw(in:NSRect(x:i*360,y:0,width:360,height:220),from:NSRect(x:694,y:292,width:360,height:220),operation:.copy,fraction:1)
 (item.0 as NSString).draw(at:NSPoint(x:i*360+16,y:232),withAttributes:[.font:NSFont.systemFont(ofSize:18),.foregroundColor:NSColor.black])
}
result.unlockFocus()
let bitmap=NSBitmapImageRep(data:result.tiffRepresentation!)!
try bitmap.representation(using:.png,properties:[:])!.write(to:root.deletingLastPathComponent().appendingPathComponent("comparison.png"))
for (name,file) in [("premult-half","3E7423A1-A614-4E30-8DF4-0C337AFD3BA5.png"),("straight-half","9EFFE19A-8720-4686-97E7-52153E5B5F8E.png"),("opaque-half","E574E1F4-043F-4CB7-804C-C07FC89F49C3.png")] {
 guard FileManager.default.fileExists(atPath:root.appendingPathComponent(file).path) else { continue }
 let image=NSBitmapImageRep(data:try Data(contentsOf:root.appendingPathComponent(file)))!
 let c=image.colorAt(x:128,y:128)!.usingColorSpace(.sRGB)!
 print(name,c.redComponent,c.greenComponent,c.blueComponent,c.alphaComponent)
}
