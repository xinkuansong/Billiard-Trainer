// Research only. Preserve the original source for exact restoration.
import Foundation
import CryptoKit

struct ContourShader {
    let original: String
    let candidate: String

    private static func digest(_ value: String) -> String {
        SHA256.hash(data: Data(value.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    init?(source: String, contour: String) {
        guard Self.digest(source) == "8c41d7918fad9bff1a6a4c8d85fd4084bfd73035fca38c216dfcd9307060d2d6",
              let start = source.range(of: "float v62RectIrradiance("),
              let end = source.range(of: "// Research-only mask predicate",
                                     range: start.upperBound..<source.endIndex)
        else { return nil }
        let modified = source.replacingCharacters(in: start.lowerBound..<end.lowerBound, with: contour)
        guard Self.digest(modified) == "fbcb504833103679c2f74ec0dd59f040c7b8edb2474cb4ea0463a3808a5c4790"
        else { return nil }
        original = source
        candidate = modified
    }

    func switchSource(_ current: String, enabled: Bool) -> String? {
        guard current.utf8.elementsEqual(original.utf8) || current.utf8.elementsEqual(candidate.utf8)
        else { return nil }
        return enabled ? candidate : original
    }
}
