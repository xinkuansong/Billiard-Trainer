// Only follow substitutions on a call's own receiver chain. A replacement inside
// a nested argument cannot fill a marker in its caller.
import Foundation
import SwiftParser
import SwiftSyntax

private struct Use: Encodable {
    let file: String
    let line: Int
    let scope, function, argument, expression: String
    let keys, replacements, values: [String]
}

private final class Templates: SyntaxVisitor {
    let file: String
    let converter: SourceLocationConverter
    var rows = [Use]()
    init(file: String, tree: SourceFileSyntax) {
        self.file = file
        converter = SourceLocationConverter(fileName: file, tree: tree)
        super.init(viewMode: .sourceAccurate)
    }

    private func directKeys(_ expression: ExprSyntax) -> [String] {
        if let member = expression.as(MemberAccessExprSyntax.self),
           member.base == nil || member.base?.trimmedDescription == "CueLanguage.Key" {
            return [member.declName.baseName.text]
        }
        if let group = expression.as(TupleExprSyntax.self), group.elements.count == 1,
           let element = group.elements.first {
            return directKeys(element.expression)
        }
        if let sequence = expression.as(SequenceExprSyntax.self) {
            let parts = Array(sequence.elements)
            if let index = parts.firstIndex(where: { $0.is(UnresolvedTernaryExprSyntax.self) }),
               let choice = parts[index].as(UnresolvedTernaryExprSyntax.self), index + 2 == parts.count {
                let lhs = directKeys(choice.thenExpression)
                let rhs = directKeys(parts[index + 1])
                if !lhs.isEmpty && !rhs.isEmpty { return lhs + rhs }
            }
        }
        return []
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        let name = node.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
            ?? node.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text ?? ""
        guard ["text", "countText", "historyNumber", "journalCount", "progress", "timeLabel",
               "libraryTitle", "styleText", "named", "average", "form", "modeText", "adjustmentValue",
               "ghostMillimeters", "multiAmount"].contains(name),
              let first = node.arguments.first, first.label == nil else { return .visitChildren }
        if name == "named" && !file.hasSuffix("/PlanDetailView.swift") { return .visitChildren }
        var replacements = [String](), values = [String]()
        if name == "styleText" || name == "form" {
            for argument in node.arguments.dropFirst() {
                let pair = argument.expression.as(TupleExprSyntax.self)?.elements
                let token = pair?.first?.expression.as(StringLiteralExprSyntax.self)?.representedLiteralValue
                replacements.append(token.map { "{" + $0 + "}" } ?? "?")
                values.append(pair?.last?.expression.trimmedDescription ?? "?")
            }
        }
        var chain = node
        while let member = chain.parent?.as(MemberAccessExprSyntax.self), member.base?.id == chain.id,
              let outer = member.parent?.as(FunctionCallExprSyntax.self), outer.calledExpression.id == member.id,
              member.declName.baseName.text == "replacingOccurrences",
              let old = outer.arguments.first, old.label?.text == "of",
              let new = outer.arguments.dropFirst().first, new.label?.text == "with" {
            replacements.append(old.expression.as(StringLiteralExprSyntax.self)?.representedLiteralValue ?? "?")
            values.append(new.expression.trimmedDescription)
            chain = outer
        }
        let keys = directKeys(first.expression)
        let line = converter.location(for: node.positionAfterSkippingLeadingTrivia).line
        var parent = node.parent
        while let current = parent, !current.is(FunctionDeclSyntax.self) { parent = current.parent }
        let scope = parent?.as(FunctionDeclSyntax.self)?.name.text ?? ""
        rows.append(Use(file: file, line: line, scope: scope, function: name, argument: first.expression.trimmedDescription,
                        expression: chain.trimmedDescription, keys: keys, replacements: replacements, values: values))
        return .visitChildren
    }
}

let encoder = JSONEncoder()
encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
for file in CommandLine.arguments.dropFirst() {
    let tree = Parser.parse(source: try String(contentsOfFile: file, encoding: .utf8))
    if tree.hasError {
        FileHandle.standardError.write(Data((file + " contains syntax errors\n").utf8))
        exit(1)
    }
    let visitor = Templates(file: file, tree: tree)
    visitor.walk(tree)
    for row in visitor.rows { print(String(decoding: try encoder.encode(row), as: UTF8.self)) }
}
