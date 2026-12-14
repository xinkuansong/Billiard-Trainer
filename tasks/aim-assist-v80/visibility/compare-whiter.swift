import AppKit
let root=URL(fileURLWithPath: CommandLine.arguments[1])
let manifest=try JSONSerialization.jsonObject(with:Data(contentsOf:root.appendingPathComponent("manifest.json"))) as! [[String:Any]]
let attachments=manifest.flatMap { $0["attachments"] as! [[String:Any]] }
let files=[("上一版 C","C"),("这次 D","D")].map { label, variant in
    (label, attachments.first { ($0["suggestedHumanReadableName"] as! String).hasPrefix("ghost-4-low-"+variant+"_0_") }!["exportedFileName"] as! String)
}
let result=NSImage(size:NSSize(width:720,height:260))
result.lockFocus()
NSColor.white.setFill();NSRect(x:0,y:0,width:720,height:260).fill()
for (i,item) in files.enumerated() {
 let img=NSImage(contentsOf:root.appendingPathComponent(item.1))!
 img.draw(in:NSRect(x:i*360,y:0,width:360,height:220),from:NSRect(x:694,y:292,width:360,height:220),operation:.copy,fraction:1)
 (item.0 as NSString).draw(at:NSPoint(x:i*360+16,y:232),withAttributes:[.font:NSFont.systemFont(ofSize:18),.foregroundColor:NSColor.black])
}
result.unlockFocus()
let bitmap=NSBitmapImageRep(data:result.tiffRepresentation!)!
try bitmap.representation(using:.png,properties:[:])!.write(to:root.deletingLastPathComponent().appendingPathComponent("comparison.png"))
