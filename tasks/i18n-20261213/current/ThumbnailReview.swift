// Offline X1 inventory. Use swift ThumbnailReview.swift <DrillThumbnails> [app/DrillThumbnails].
import Foundation
import CryptoKit
import ImageIO
import Vision

struct ThumbnailReview: Encodable {
    struct Detection: Encodable {
        let text: String
        let confidence: Float
        let bounds: CGRect
    }
    let file: String
    let sha256: String
    let width, height: Int
    let detections: [Detection]
}

func inventory(_ url: URL) throws -> [String] {
    try FileManager.default.contentsOfDirectory(atPath: url.path).filter { !$0.hasPrefix(".") }.sorted()
}

let root = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let names = try inventory(root)
precondition(names.count == 74 && Set(names).count == names.count)
let bundle = CommandLine.arguments.dropFirst(2).first.map { URL(fileURLWithPath: $0, isDirectory: true) }
if let bundle {
    let shipped = try inventory(bundle)
    precondition(shipped == names)
}

var results: [ThumbnailReview] = []
for name in names {
    let record = try autoreleasepool { () throws -> ThumbnailReview in
        precondition(name.hasSuffix(".png"))
        let data = try Data(contentsOf: root.appendingPathComponent(name))
        if let bundle {
            let actual = try Data(contentsOf: bundle.appendingPathComponent(name))
            precondition(data == actual, "Recheck compiled resource " + name)
        }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) == 1,
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              image.width == 2 * image.height else { throw CocoaError(.fileReadCorruptFile) }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["zh-Hans", "zh-Hant", "en-US"]
        request.usesLanguageCorrection = false
        request.minimumTextHeight = 0.01
        try VNImageRequestHandler(cgImage: image).perform([request])
        let detections = (request.results ?? []).compactMap { item -> ThumbnailReview.Detection? in
            guard let candidate = item.topCandidates(1).first else { return nil }
            return .init(text: candidate.string, confidence: candidate.confidence, bounds: item.boundingBox)
        }
        return .init(file: name, sha256: SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined(),
                     width: image.width, height: image.height, detections: detections)
    }
    results.append(record)
}
let encoder = JSONEncoder()
encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
FileHandle.standardOutput.write(try encoder.encode(results))
