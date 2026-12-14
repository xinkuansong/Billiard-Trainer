// Two opaque type plates for the W5 inspection reel. Native footage occupies both 16:9 windows.
import AppKit
import Foundation

let output=URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
func color(_ rgb:Int) -> NSColor {
    NSColor(srgbRed:CGFloat(rgb >> 16)/255, green:CGFloat((rgb >> 8) & 255)/255,
            blue:CGFloat(rgb & 255)/255,alpha:1)
}
let gold=color(0xF6CF81), snow=color(0xF1F6ED), pale=color(0xB2CFC1)
for freeze in [true,false] {
    let bitmap=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:1080,pixelsHigh:1920,bitsPerSample:8,
        samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:bitmap)
    func rect(_ x:Int,_ y:Int,_ w:Int,_ h:Int,_ c:NSColor) {
        c.setFill()
        NSBezierPath(rect:NSRect(x:x,y:1920-y-h,width:w,height:h)).fill()
    }
    func label(_ text:String,_ x:CGFloat,_ y:CGFloat,_ pt:CGFloat,_ weight:NSFont.Weight,_ c:NSColor) {
        let font=NSFont.systemFont(ofSize:pt,weight:weight)
        let attrs:[NSAttributedString.Key:Any]=[.font:font,.foregroundColor:c]
        let size=(text as NSString).size(withAttributes:attrs)
        precondition(x+size.width<=1040)
        (text as NSString).draw(at:NSPoint(x:x,y:1920-y-size.height),withAttributes:attrs)
    }
    rect(0,0,1080,1920,color(0x102B26))
    label("球迹   /   瞄准方法",44,38,31,.medium,pale)
    label(freeze ? "首碰定格":"原速回放",870,38,31,.semibold,gold)
    label("同样的右塞，只改杆向",42,94,70,.bold,snow)
    for (i,y) in [211,915].enumerated() {
        rect(44,y+6,7,41,i==0 ? gold:color(0x96E5B9))
        label(i==0 ? "A    沿几何线出杆":"B    杆向修正 \(CommandLine.arguments[2])°",71,CGFloat(y),41,.semibold,snow)
        label(i==0 ? "几何直打":"自动修正",861,CGFloat(y+6),34,.medium,pale)
    }
    rect(44,1590,992,2,color(0x41665C))
    label(freeze ? "看白球碰到黑八的哪一侧。":"盯住黑八，再看白球停在哪儿。",44,1632,46,.semibold,snow)
    label("球心距 60 厘米    /    切角 30°    /    右塞 0.3 R",44,1720,36,.regular,pale)
    label("CuePhys 平面模拟     ·     杆头速度 \(CommandLine.arguments[3]) 米/秒",44,1800,32,.medium,pale)
    NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using:.png,properties:[:])!.write(to:output.appendingPathComponent(freeze ? "freeze.png":"live.png"))
}
