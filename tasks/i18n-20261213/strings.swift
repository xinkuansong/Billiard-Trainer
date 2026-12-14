import Foundation
import SwiftParser
import SwiftSyntax

final class Visitor: SyntaxVisitor {
    let file: String
    let locations: SourceLocationConverter
    init(_ file: String, _ source: SourceFileSyntax) {
        self.file = file
        locations = SourceLocationConverter(fileName: file, tree: source)
        super.init(viewMode: .sourceAccurate)
    }
    override func visit(_ node: StringLiteralExprSyntax) -> SyntaxVisitorContinueKind {
        let parts = node.segments.compactMap { $0.as(StringSegmentSyntax.self)?.content.text }
        guard parts.joined().unicodeScalars.contains(where: { (0x4e00...0x9fff).contains($0.value) }) else { return .visitChildren }
        var parent = node.parent
        var kind = "other"
        var call = ""
        while let p = parent {
            if p.is(EnumCaseElementSyntax.self) { kind = "raw"; break }
            if p.is(FunctionDeclSyntax.self) || p.is(VariableDeclSyntax.self) || p.is(ClosureExprSyntax.self) { break }
            if let c = p.as(FunctionCallExprSyntax.self) {
                call = c.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text ?? c.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text ?? "call"
                switch call {
                case "print", "debugPrint", "assert", "fatalError", "preconditionFailure","assertionFailure","debug","trace","info","notice","warning","error","fault","NSLog": kind = "diagnostic?"
                case "Text", "Label", "Button", "Section", "Toggle", "Picker", "TextField", "navigationTitle","Menu","alert","confirmationDialog","accessibilityLabel","accessibilityHint","accessibilityValue","Link","ProgressView": kind = "ui"
                default: kind = "call"
                }
                break
            }
            parent = p.parent
        }
        let line = locations.location(for: node.positionAfterSkippingLeadingTrivia).line
        let value = node.segments.map { $0.as(StringSegmentSyntax.self)?.content.text ?? "{…}" }.joined()
        let entry = [file,String(line),kind,call,value]
        print(String(decoding: try! JSONEncoder().encode(entry),as: UTF8.self))
        return .visitChildren
    }
}
for path in CommandLine.arguments.dropFirst() {
    let tree = Parser.parse(source:try String(contentsOfFile:path,encoding:.utf8))
    if tree.hasError { FileHandle.standardError.write(Data((path+" contains syntax errors\n").utf8)) }
    Visitor(path,tree).walk(tree)
}
