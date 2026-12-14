import Foundation
import CryptoKit

/// Only the two frozen, single-tint sources qualify. Keep the LTC function unchanged.
/// Install after rail material setup. Restore before removing the rail finish.
enum ScalarCloth {
    private enum Program: CaseIterable {
        case analytic, field

        var original: String {
            switch self {
            case .analytic: return "8c41d7918fad9bff1a6a4c8d85fd4084bfd73035fca38c216dfcd9307060d2d6"
            case .field: return "8f4324d0bc1fc7f93e2aea3b0ecf94b4e2488cffce7d309cb5eb115f6767a3a1"
            }
        }

        var scalar: String {
            switch self {
            case .analytic: return "754539a21ad9b640ecfaec380336127901eb2fc0b6b7855786c2b8cb7cd467de"
            case .field: return "937fbe4b8f2e57bd93330c6dc6ec665e1aee898d8fee25bff5ba47d8ec1adc27"
            }
        }
    }

    private static func digest(_ source: String) -> String {
        SHA256.hash(data: Data(source.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    static func replacing(_ source: String) -> String? { convert(source, restore: false) }
    static func restoring(_ source: String) -> String? { convert(source, restore: true) }

    private static func convert(_ source: String, restore: Bool) -> String? {
        let hash = digest(source)
        guard let route = Program.allCases.first(where: { (restore ? $0.scalar : $0.original) == hash })
        else { return nil }
        let first = route == .field ? "ClothIntegral clothReferenceIntegral(" : "#pragma body"
        let last = route == .field ? "return {E,unoccludedE,S};" : "E=v62PanelDiffuse("
        guard let start = source.range(of: first)?.upperBound,
              let end = source.range(of: last, range: start..<source.endIndex)?.upperBound else { return nil }
        let rgb = route == .field ? "float3 E=0,unoccludedE=0,S=0;" :
            "float3 E=float3(0.0);float3 unoccludedE=float3(0.0);float3 S=float3(0.0);"
        let finish = "float3 tint=float3(1,0.985,0.96);\nfloat3 E=er*tint,unoccludedE=ur*tint,S=sr*tint;\n"
        let edits = [
            (rgb, "float er=0.0,ur=0.0,sr=0.0;"),
            ("float3 weighted=float3(1,0.985,0.96)*", "float weighted="),
            ("unoccludedE+=weighted; E+=weighted*visibility; S+=weighted", "ur+=weighted; er+=weighted*visibility; sr+=weighted"),
            (last, finish + last)
        ]
        var body = String(source[start..<end])
        for (original, optimized) in edits {
            body = body.replacingOccurrences(of: restore ? optimized : original, with: restore ? original : optimized)
        }
        let result = source.replacingCharacters(in: start..<end, with: body)
        return digest(result) == (restore ? route.original : route.scalar) ? result : nil
    }
}
