// macOS ImageIO helper for export_figures.py. Only the Python driver selects inputs.
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum FigureError: Error { case invalid(String) }

func decode(_ url: URL, _ type: UTType, height: Int) throws -> CGImage {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          CGImageSourceGetType(source) as String? == type.identifier,
          CGImageSourceGetCount(source) == 1,
          let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any],
          (properties[kCGImagePropertyOrientation as String] as? Int ?? 1) == 1,
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
          image.width == 1440, image.height == height else {
        throw FigureError.invalid("\(url.path): expected upright \(type.identifier) 1440x\(height)")
    }
    return image
}

func encodeTop(_ master: CGImage, _ output: URL, quality: Int) throws {
    let bytes = NSMutableData()
    guard let scene = master.cropping(to: CGRect(x: 0, y: 0, width: 1440, height: 2560)),
          let destination = CGImageDestinationCreateWithData(bytes, UTType.heic.identifier as CFString, 1, nil) else {
        throw FigureError.invalid("Cannot crop/encode \(output.path)")
    }
    let settings = [kCGImageDestinationLossyCompressionQuality: Double(quality) / 100]
    CGImageDestinationAddImage(destination, scene, settings as CFDictionary)
    guard CGImageDestinationFinalize(destination) else {
        throw FigureError.invalid("Cannot finalize \(output.path)")
    }
    try (bytes as Data).write(to: output, options: .withoutOverwriting)
}

// Decode both full frames at native resolution, independently of CGImage.cropping.
// Find the best vertical alignment across all possible offsets including 1, 80 and 160.
func gray(_ image: CGImage) throws -> CGContext {
    guard let context = CGContext(data: nil, width: image.width, height: image.height,
                                  bitsPerComponent: 8, bytesPerRow: image.width,
                                  space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0) else {
        throw FigureError.invalid("Cannot allocate comparison buffer")
    }
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    return context
}

func verifyTop(_ master: CGImage, _ candidate: CGImage) throws {
    let reference = try gray(master), actual = try gray(candidate)
    try withExtendedLifetime((reference, actual)) {
        guard let src = reference.data?.assumingMemoryBound(to: UInt8.self),
              let dst = actual.data?.assumingMemoryBound(to: UInt8.self) else {
            throw FigureError.invalid("Missing pixel data")
        }
        var errors = [Int](repeating: 0, count: master.height - candidate.height + 1)
        // A prime stride coprime to the row width spreads samples across columns.
        for offset in errors.indices {
            for index in stride(from: 0, to: candidate.width * candidate.height, by: 257) {
                errors[offset] += abs(Int(src[index + offset * master.width]) - Int(dst[index]))
            }
        }
        let best = errors.indices.min { errors[$0] < errors[$1] } ?? -1
        guard best == 0, !errors.dropFirst().contains(errors[0]) else {
            throw FigureError.invalid("Expected unique top crop, best offset \(best)")
        }
    }
}

func run() throws {
    let args = CommandLine.arguments
    guard args.count >= 7, ["build", "check"].contains(args[1]),
          let quality = Int(args[5]), (1...100).contains(quality) else {
        throw FigureError.invalid("Expected build|check masters published destination quality [stems...]")
    }
    for stem in args.dropFirst(6) {
        try autoreleasepool {
            guard !stem.isEmpty, !stem.contains("/") else {
                throw FigureError.invalid("Expected filename stem")
            }
            let initial = stem.hasSuffix("_initial")
            let height = initial ? 2560 : 2720
            let source = URL(fileURLWithPath: args[2]).appendingPathComponent(stem + ".png")
            let published = URL(fileURLWithPath: args[3]).appendingPathComponent(stem + ".heic")
            let output = URL(fileURLWithPath: args[4]).appendingPathComponent(stem + ".heic")
            let master = try decode(source, .png, height: height)
            _ = try decode(published, .heic, height: height)
            if args[1] == "build" {
                if initial {
                    try FileManager.default.copyItem(at: published, to: output)
                } else {
                    try encodeTop(master, output, quality: quality)
                }
            }
            let image = try decode(output, .heic, height: 2560)
            if !initial {
                do { try verifyTop(master, image) }
                catch { throw FigureError.invalid("\(stem): \(error)") }
            }
            print("\(stem).heic 1440x2560 \(initial ? "reuse" : "verified top offset 0")")
        }
    }
}

do { try run() }
catch {
    FileHandle.standardError.write(Data("\(error)\n".utf8))
    exit(1)
}
