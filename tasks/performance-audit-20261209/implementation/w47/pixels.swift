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

let home=CommandLine.arguments[1]
let arm=CommandLine.arguments[2]
let reference=CommandLine.arguments.count>3 ? CommandLine.arguments[3] : "A"
var summary=[String:Any]()
let idle = CommandLine.arguments.count>4
for name in idle ? ["changed","awake"] : ["before","release","loupe"] {
    let source=idle ? "idle" : name
    let a=Pixels(path:"\(home)/\(reference)/result/\(source).png")
    let b=Pixels(path:"\(home)/\(arm)/result/\(name).png")
    precondition(a.w==b.w && a.h==b.h)
    var minX=a.w,minY=a.h,maxX = -1,maxY = -1,changed=0,peak=0
    var tiles=[String:Int]()
    var colors=Set<Int>()
    for i in 0..<(a.w*a.h) {
        let x=i%a.w, y=i/a.w, offset=i*4
        if x>a.w/4 && x<3*a.w/4 && y>a.h/4 && y<3*a.h/4 {
            colors.insert(Int(a.rgba[offset])<<16 | Int(a.rgba[offset+1])<<8 | Int(a.rgba[offset+2]))
        }
        var delta=0
        for k in 0..<4 { delta=max(delta,abs(Int(a.rgba[offset+k])-Int(b.rgba[offset+k]))) }
        guard delta>0 else {continue}
        changed+=1
        peak=max(peak,delta)
        minX=min(x,minX);maxX=max(x,maxX);minY=min(y,minY);maxY=max(y,maxY)
        tiles["\(x/128),\(y/128)",default:0]+=1
    }
    let row:[String:Any]=["w":a.w,"h":a.h,"total":a.w*a.h,"peak":peak,"changed":changed,"rect":[minX,minY,maxX,maxY],"centerColors":colors.count,"tiles128":tiles]
    summary[name]=row
}
print(String(data:try JSONSerialization.data(withJSONObject:summary,options:[.prettyPrinted,.sortedKeys]),encoding:.utf8)!)
