// Inspect only the stored RGB plane. Do not rotate, crop or repair the attachment.
import Foundation
import CoreGraphics
import ImageIO
let url = URL(fileURLWithPath: CommandLine.arguments[1])
let source = CGImageSourceCreateWithURL(url as CFURL, nil)!
let im = CGImageSourceCreateImageAtIndex(source, 0, nil)!
let data = im.dataProvider!.data!
let bytes = CFDataGetBytePtr(data)!
precondition(im.bitsPerPixel == 32 && im.bitsPerComponent == 8 && im.alphaInfo == .noneSkipLast)
func blank(_ x: Int) -> Bool {
    for y in 0..<im.height {
        let i = y * im.bytesPerRow + x * 4
        if bytes[i] != 0 || bytes[i+1] != 0 || bytes[i+2] != 0 { return false }
    }
    return true
}
let black = (0..<im.width).reversed().prefix(while: blank).count
let result: [String:Any] = ["name":url.lastPathComponent, "width":im.width, "height":im.height, "trailingBlackColumns":black]
FileHandle.standardOutput.write(try JSONSerialization.data(withJSONObject:result,options:[.prettyPrinted,.sortedKeys]))
