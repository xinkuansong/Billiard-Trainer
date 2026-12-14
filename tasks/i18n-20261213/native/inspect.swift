import Foundation
import ImageIO
import CoreGraphics
import CryptoKit

var seen = Set<String>()
for path in CommandLine.arguments.dropFirst() {
    let url = URL(fileURLWithPath:path)
    let bytes = try Data(contentsOf:url)
    let hash = SHA256.hash(data:bytes).map { String(format:"%02x",$0) }.joined()
    precondition(seen.insert(hash).inserted, "Repeated screenshot: \(path)")
    guard let source = CGImageSourceCreateWithURL(url as CFURL,nil),
          let properties = CGImageSourceCopyPropertiesAtIndex(source,0,nil) as? [String:Any],
          let w=properties[kCGImagePropertyPixelWidth as String] as? Int,
          let h=properties[kCGImagePropertyPixelHeight as String] as? Int,
          let image = CGImageSourceCreateThumbnailAtIndex(source,0,
             [kCGImageSourceCreateThumbnailFromImageAlways:true,kCGImageSourceThumbnailMaxPixelSize:160] as CFDictionary)
    else { fatalError("Unreadable \(path)") }
    var gray=[UInt8](repeating:0,count:160*160)
    gray.withUnsafeMutableBytes { buffer in
        let ctx=CGContext(data:buffer.baseAddress,width:160,height:160,bitsPerComponent:8,bytesPerRow:160,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:0)!
        ctx.draw(image,in:CGRect(x:0,y:0,width:160,height:160))
    }
    precondition(w>=640 && h>=640 && Int(gray.max()!)-Int(gray.min()!)>70, "Invalid screenshot \(path)")
    print(url.lastPathComponent,w,h,bytes.count,gray.map(Int.init).reduce(0,+)/gray.count,hash)
}
