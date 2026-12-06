import Foundation

/// Production model resource identities. Historical filenames remain stable for caches.
/// Trial originals are archived in the repository and are no longer packaged.
enum ModelAssetTrial {
    // Constant-channel compaction, 1024px wood maps and 2,880 triangles per ball.
    private static let assetSHA256: [String: String] = [
        "ModelTrial20261010_TaiQiuZhuo.usdz": "73e43df002f07637656b767fdc105033d10f0d764f6d91aa7a5276cf1c885fb6",
        "ModelTrial20261010_CueUV.usdz": "9a864e590afd39a1b3f2cf2a7caaef92c26546552988d67472d61410a38292a3",
    ]
    static func identity(_ name: String, subdirectory: String? = nil) -> String {
        guard let source = url(name, subdirectory: subdirectory, logsSelection: false) else { return "missing:" + name }
        return source.lastPathComponent + ":" + (assetSHA256[source.lastPathComponent] ?? "unversioned")
    }
    private static let productionNames: Set<String> = ["TaiQiuZhuo", "CueUV"]

    static func url(_ name: String, subdirectory: String? = nil,
                    bundle: Bundle = .main,
                    logsSelection: Bool = true) -> URL? {
        if productionNames.contains(name) {
            let resource = "ModelTrial20261010_" + name
            let url = bundle.url(forResource: resource, withExtension: "usdz")
            if logsSelection {
                if let url { NSLog("[ModelAssetTrial] selected %@", url.lastPathComponent) }
                else { NSLog("[ModelAssetTrial] missing production model %@", resource) }
            }
            return url
        }
        return bundle.url(forResource: name, withExtension: "usdz", subdirectory: subdirectory)
    }
}
