import Foundation
import CoreGraphics
import ImageIO

// Specific to the SE light-mode shot 4 screenshots after scrolling.
// Use both visible felt and caption-bar color. A blank missing image must fail.
func counts(_ url: URL) -> (felt: Int, amber: Int) {
    let source = CGImageSourceCreateWithURL(url as CFURL, nil)!
    let frame = CGImageSourceCreateImageAtIndex(source, 0, nil)!
    let w = frame.width, h = frame.height
    precondition(w == 750 && h == 1334)
    var pixels = [UInt8](repeating: 0, count: w*h*4)
    pixels.withUnsafeMutableBytes { data in
        let ctx = CGContext(data: data.baseAddress, width: w, height: h, bitsPerComponent: 8,
                            bytesPerRow: w*4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(frame, in: CGRect(x: 0, y: 0, width: w, height: h))
    }
    var felt = 0, amber = 0
    for i in stride(from: 0, to: pixels.count, by: 4) {
        let r = Int(pixels[i]), g = Int(pixels[i+1]), b = Int(pixels[i+2])
        if g > 95 && g-r > 65 && g-b > 65 { felt += 1 }
        if r > 150 && g > 80 && r-g > 30 && g-b > 70 { amber += 1 }
    }
    return (felt, amber)
}

for file in ["readout-en.png", "shot4-tw.png"] {
    for (index, path) in CommandLine.arguments.dropFirst().enumerated() {
        let values = counts(URL(fileURLWithPath: path).appendingPathComponent(file))
        print(index == 0 ? "before" : "after", file, values)
        precondition(values.felt > 50_000)
        precondition(index == 0 ? values.amber > 200 : values.amber < 20)
    }
}
