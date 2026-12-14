import AppKit
// Analysis contact sheet from original XCTest PNGs. Input is an explicit JSON [{label,path}].
let entries=try JSONSerialization.jsonObject(with:Data(contentsOf:URL(fileURLWithPath:CommandLine.arguments[1]))) as! [[String:String]]
let width=600,height=310,columns=2,rows=(entries.count+1)/2
let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:width*columns,pixelsHigh:height*rows,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
NSGraphicsContext.saveGraphicsState();NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:rep)
NSColor(white:0.12,alpha:1).setFill();NSRect(x:0,y:0,width:width*columns,height:height*rows).fill()
for (i,item) in entries.enumerated() {
 let img=NSImage(contentsOfFile:item["path"]!)!
 let x=(i%columns)*width,y=(rows-1-i/columns)*height
 let scale=min(CGFloat(width)/img.size.width,CGFloat(height-30)/img.size.height)
 let target=NSRect(x:CGFloat(x)+(CGFloat(width)-img.size.width*scale)/2,y:CGFloat(y),width:img.size.width*scale,height:img.size.height*scale)
 img.draw(in:target)
 (item["label"]! as NSString).draw(at:NSPoint(x:x+8,y:y+height-25),withAttributes:[.font:NSFont.systemFont(ofSize:14),.foregroundColor:NSColor.white])
}
NSGraphicsContext.restoreGraphicsState()
try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:CommandLine.arguments[2]))
