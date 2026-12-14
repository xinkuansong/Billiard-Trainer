import Foundation
import CoreGraphics
import ImageIO

struct Pixels {
    var rgba:[UInt8]
    let w:Int
    let h:Int
    init(path:String) {
        let src=CGImageSourceCreateWithURL(URL(fileURLWithPath:path) as CFURL,nil)!
        let image=CGImageSourceCreateImageAtIndex(src,0,nil)!
        w=image.width
        h=image.height
        var data=[UInt8](repeating:0,count:w*h*4)
        let width=w, height=h
        data.withUnsafeMutableBytes { raw in
            let ctx=CGContext(data:raw.baseAddress,width:width,height:height,bitsPerComponent:8,bytesPerRow:width*4,
                space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.draw(image,in:CGRect(x:0,y:0,width:width,height:height))
        }
        rgba=data
    }
}

// Pixel equality is checked over the full image. Subcounts locate differences; never mask a region.
let path=CommandLine.arguments[1], mode=CommandLine.arguments[2]
let candidate=mode=="first" ? "Q":"D"
let base=Pixels(path:path+"/A.png"), test=Pixels(path:path+"/"+candidate+".png")
let restore=Pixels(path:path+"/restore.png")
func compare(_ a:Pixels,_ b:Pixels)->[String:Any] {
    precondition(a.w==b.w && a.h==b.h && a.w==2360 && a.h==1640)
    var changed=0,peak=0,alpha=0,gt1=0,total=0,hud=0,mark=0
    var x0=a.w,y0=a.h,x1=0,y1=0
    for p in 0..<(a.w*a.h) {
        let i=4*p,x=p%a.w,y=p/a.w
        var val=0
        for j in 0...3 {
            let dif=abs(Int(a.rgba[i+j])-Int(b.rgba[i+j]))
            val=max(val,dif)
            total+=dif
            if j==3 && dif>0 {alpha+=1}
        }
        if val>32 && Int(b.rgba[i])-Int(b.rgba[i+1])>64 {mark+=1}
        if val>0 {
            x0=min(x,x0);x1=max(x,x1);y0=min(y,y0);y1=max(y,y1)
            peak=max(peak,val);changed+=1
            if val>1 {gt1+=1}
            if (2176..<2264).contains(x) && (84..<132).contains(y) {hud+=1}
        }
    }
    return ["peak":peak,"changed":changed,"alpha":alpha,"greaterThanOne":gt1,"readout":hud,
            "sum":total,"mark":mark,"rect":[x0,y0,x1,y1],"pixels":a.w*a.h]
}
var report=[String:[String:Any]]()
report["candidate"]=compare(base,test)
report["restore"]=compare(base,restore)
report["secondComparison"]=compare(restore,test)
if mode=="third" {report["marker"]=compare(test,Pixels(path:path+"/mark.png"))}
let raw=try JSONSerialization.data(withJSONObject:report,options:[.prettyPrinted,.sortedKeys])
try raw.write(to:URL(fileURLWithPath:CommandLine.arguments[3]))
print(mode,report["candidate"]!,report["restore"]!,report["marker"]?["mark"] ?? 0)
