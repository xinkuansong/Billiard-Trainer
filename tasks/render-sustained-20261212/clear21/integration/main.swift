import Foundation

// Standalone fixture runner. The expected B is never an input of the generator.
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
func data(_ file: String) throws -> Data { try Data(contentsOf: folder.appendingPathComponent(file)) }
let source = try String(contentsOf: folder.appendingPathComponent("N"), encoding: .utf8)
let metadata = try JSONDecoder().decode([String:String].self, from: data("receipt.json"))
typealias Context = R21Cloth.Context
typealias Support = DailyClothSupportExperiment
func state(_ request: Support.Request = .guardCombo, requested: Bool = true,
           effective: Bool = true, reason: String? = nil, capacity: Int = 16,
           variant: String = Support.guardAlgorithmVersion, profile: String = "R",
           sampling: String = "reference") -> Support.State {
    Support.State(request: request, requested: requested, effective: effective, variant: variant,
                  fallbackReason: reason, capacity: capacity, profile: profile, sampling: sampling)
}
let valid = Context(enabled: true, page: .dailyClearance, recipe: .liveReference,
                    supportsFloatFiltering: false, origin: .streamedW30, state: state(),
                    generatedSlots: 16, boundSlots: 16, uniformBytes: 256,
                    hasStaticField: false, hasLTC: false, prototype: false, hasOtherProgram: false,
                    twoReferencePanels: true, geometrySHA: metadata["geometry"], fragmentSHA: metadata["fragment"])
var passed = [String]()
func check(_ name: String, _ value: String?, _ expected: String?) {
    guard value.map({ Data($0.utf8) }) == expected.map({ Data($0.utf8) }) else { fatalError(name) }
    passed.append(name)
}
func resolve(_ value: String?, _ context: Context? = valid) -> String? {
    R21Cloth.resolve(value, context: context)
}
if CommandLine.arguments.contains("--drift") {
    check("edited math must fail closed", resolve(source), source)
} else {
    guard let b = resolve(source), b != source else { fatalError("not installed") }
    try Data(b.utf8).write(to: folder.appendingPathComponent("generated"))
    check("device B", b, String(decoding: try data("expected"), as: UTF8.self))
    check("idempotent install", resolve(b), b)
    var recheck = valid
    recheck.origin = .revalidateOwned
    check("reuse cannot promote N", resolve(source, recheck), source)
    check("reuse verified B", resolve(b, recheck), b)
    recheck.hasStaticField = true
    check("stale table with new field", resolve(b, recheck), source)
    check("missing surface", resolve(nil), nil)
    check("missing context", resolve(source, nil), source)
    check("withdraw", resolve(b, nil), source)
    check("restore twice", resolve(resolve(b, nil), nil), source)
    check("reinstall", resolve(resolve(b, nil)), b)
    let cases: [(String, (inout Context) -> Void)] = [
        ("off", { $0.enabled = false }), ("page absent", { $0.page = nil }),
        ("recipe absent", { $0.recipe = nil }), ("filter unknown", { $0.supportsFloatFiltering = nil }),
        ("filter available", { $0.supportsFloatFiltering = true }),
        ("not streamed", { $0.origin = .other }),
        ("field installed", { $0.hasStaticField = true }), ("LTC installed", { $0.hasLTC = true }),
        ("prototype", { $0.prototype = true }), ("other program", { $0.hasOtherProgram = true }),
        ("unverified lights", { $0.twoReferencePanels = false }),
        ("no geometry", { $0.geometrySHA = nil }), ("no fragment", { $0.fragmentSHA = nil }),
        ("drift geometry", { $0.geometrySHA = "wrong" }), ("drift fragment", { $0.fragmentSHA = "wrong" }),
        ("slots missing", { $0.boundSlots = nil }), ("payload missing", { $0.uniformBytes = nil }),
        ("padded generation", { $0.generatedSlots = 5 }), ("expanded", { $0.generatedSlots = 32 }),
        ("bound mismatch", { $0.boundSlots = 32 }), ("short payload", { $0.uniformBytes = 255 }),
        ("extra payload", { $0.uniformBytes = 512 }), ("other capacity", { $0.state = state(capacity: 32) }),
        ("support inactive", { $0.state = state(effective: false) }),
        ("support not requested", { $0.state = state(requested: false) }),
        ("support fallback", { $0.state = state(reason: "unsupported") }),
        ("support drift", { $0.state = state(variant: "unknown") }),
        ("profile", { $0.state = state(profile: "other") }), ("sampling", { $0.state = state(sampling: "other") })
    ]
    func reject(_ name: String, _ change: (inout Context) -> Void) {
        var context = valid
        change(&context)
        check("keep N: " + name, resolve(source, context), source)
        check("undo B: " + name, resolve(b, context), source)
    }
    for (name, change) in cases { reject(name, change) }
    for page in TablePreferencePage.allCases where page != .dailyClearance {
        reject(page.rawValue) { $0.page = page }
    }
    for recipe: TableRenderRecipe in [.legacyMobile, .teachingPlain, .plainLegacy, .studioLegacy] {
        reject(recipe.rawValue) { $0.recipe = recipe }
    }
    for request in Support.Request.allCases where request != .guardCombo {
        reject(request.rawValue) { $0.state = state(request) }
    }
    for (i, text) in [source+" ", source+"#pragma body", "", b+" ", source+"\u{0}",
                      source.replacingOccurrences(of: "contactBalls[16]", with: "contactBalls[32]"),
                      source.replacingOccurrences(of: "// v64ClothNap", with: "// changed")].enumerated() {
        precondition(text != source)
        check("source drift \(i)", resolve(text), text)
        check("unowned restore \(i)", resolve(text, nil), text)
    }
    for name in ["M", "other"] {
        let text = String(decoding: try data(name), as: UTF8.self)
        check(name, resolve(text), text)
        check("preserve " + name, resolve(text, nil), text)
    }
}
print(String(decoding: try JSONEncoder().encode(passed), as: UTF8.self))
