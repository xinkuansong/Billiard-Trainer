import Foundation

@main struct Verify {
    static func main() throws {
        let root=URL(fileURLWithPath:CommandLine.arguments[1])
        func read(_ file:String) throws -> String {
            try String(contentsOf:root.appendingPathComponent(file),encoding:.utf8)
        }
        let source=try read("W30-W.surface")
        let contour=try read("contour.metal")
        let expected=try read("W30-T.surface")
        guard let pair=ContourShader(source:source,contour:contour) else {fatalError("assembly failed")}
        precondition(pair.candidate.utf8.elementsEqual(expected.utf8))
        precondition(pair.switchSource(source,enabled:true)==expected)
        precondition(pair.switchSource(expected,enabled:false)==source)
        precondition(pair.switchSource(expected,enabled:true)==expected)
        precondition(pair.switchSource(source+" ",enabled:true)==nil)
        precondition(ContourShader(source:expected,contour:contour)==nil)
        precondition(ContourShader(source:source,contour:contour+" ")==nil)
        let other=source.replacingOccurrences(of:"12.96944123374527",with:"12.0")
        precondition(ContourShader(source:other,contour:contour)==nil)
        print("W30 -> T byte identity, restoration, repeat, stale and changed source guards passed")
    }
}
