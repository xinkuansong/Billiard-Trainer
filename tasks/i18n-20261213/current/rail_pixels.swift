import Foundation
import ImageIO
import CoreGraphics
for file in CommandLine.arguments.dropFirst() {
    let url = URL(fileURLWithPath: file)
    let input = CGImageSourceCreateWithURL(url as CFURL,nil)!
    let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways:true,
                                   kCGImageSourceThumbnailMaxPixelSize:3000,
                                   kCGImageSourceCreateThumbnailWithTransform:true]
    let image = CGImageSourceCreateThumbnailAtIndex(input, 0, options as CFDictionary)!
    let width = image.width, height = image.height
    precondition(width > height)
    let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
    let context = CGContext(data:nil, width:width, height:height, bitsPerComponent:8, bytesPerRow:width*4,
                            space:rgb,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.draw(image, in:CGRect(x:0,y:0,width:width,height:height))
    let data = context.data!.assumingMemoryBound(to:UInt8.self)
    var hits = [[Int]]()
    for y in 0..<height {
        for x in 0..<width {
            let address = (y*width+x)*4
            let r = data[address], g = data[address+1], b = data[address+2]
            if r > 200 && g > 152 && b < 115 { hits.append([x,y]) }
        }
    }
    let output: [String:Any] = ["file":file,"width":width,"height":height,"yellow":hits]
    print(String(decoding:try JSONSerialization.data(withJSONObject:output), as:UTF8.self))
}
