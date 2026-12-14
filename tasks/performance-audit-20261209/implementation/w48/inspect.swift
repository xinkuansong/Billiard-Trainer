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

let dir=CommandLine.arguments[1]
let arm=CommandLine.arguments[2]
let ref=CommandLine.arguments[3]
let names=Array(CommandLine.arguments.dropFirst(4))
var data:[String:Any]=[:]
for name in names {
    let pair=name.components(separatedBy:"@")
    let a=Pixels(path:"\(dir)/\(ref)/result/\(pair.first!).png")
    let b=Pixels(path:"\(dir)/\(arm)/result/\(pair.last!).png")
    precondition(a.w==b.w && a.h==b.h)
    var diffs=[[String:Any]]()
    var total=0, peak=0, bins=[String:Int]()
    for i in 0..<(a.w*a.h) {
        let x=i%a.w, y=i/a.w, offset=i*4
        var delta=0
        for k in 0..<4 { delta=max(delta,abs(Int(a.rgba[offset+k])-Int(b.rgba[offset+k]))) }
        guard delta>0 else {continue}
        total+=1
        peak=max(peak,delta)
        bins[String(delta),default:0]+=1
        if diffs.count<20 {
            diffs.append(["x":x,"y":y,"ref":Array(a.rgba[offset..<(offset+4)]),"arm":Array(b.rgba[offset..<(offset+4)])])
        }
    }
    data[name]=["changed":total,"peak":peak,"examples":diffs,"levels":bins,"width":a.w,"height":a.h]
}
print(String(data:try JSONSerialization.data(withJSONObject:data,options:[.sortedKeys]),encoding:.utf8)!)
