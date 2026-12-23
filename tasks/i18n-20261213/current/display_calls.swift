// Supplement the original Chinese-only inventory. A hit needs a caller review.
import Foundation
import SwiftParser
import SwiftSyntax

private let native: Set<String> = [
    "Text", "Label", "Button", "Section", "Toggle", "Picker", "TextField",
    "SecureField", "Menu", "GroupBox", "Link", "ProgressView", "ContentUnavailableView",
    "navigationTitle", "navigationBarTitle", "navigationSubtitle", "alert", "confirmationDialog",
    "accessibilityLabel", "accessibilityValue", "accessibilityHint", "accessibilityInputLabels",
    "accessibilityAction", "accessibility", "help", "searchable", "ShareLink", "setTitle",
    "TextEditor", "DatePicker", "Slider", "Stepper", "Tab", "NavigationLink", "LabeledContent",
    "UIAlertController", "UIAlertAction", "UIBarButtonItem"
]

private struct Hit: Encodable {
    let file: String
    let line: Int
    let call, parameter, value, scope: String
    let guards: [String]
    let preview: Bool
    let wrappers: [String]
}

private final class DisplayVisitor: SyntaxVisitor {
    let file: String
    let locations: SourceLocationConverter
    var hits = [Hit]()
    init(file: String, tree: SourceFileSyntax) {
        self.file = file
        locations = SourceLocationConverter(fileName: file, tree: tree)
        super.init(viewMode: .sourceAccurate)
    }

    // #else and #elseif also depend on every preceding clause in this group.
    private func branch(_ current: IfConfigClauseSyntax) -> String {
        var parts = [String]()
        if let siblings = current.parent?.as(IfConfigClauseListSyntax.self) {
            for clause in siblings {
                let condition = clause.condition.map { " " + $0.trimmedDescription } ?? ""
                parts.append(clause.poundKeyword.text + condition)
                if clause.id == current.id { break }
            }
        }
        return parts.joined(separator: " / ")
    }

    override func visit(_ node: StringLiteralExprSyntax) -> SyntaxVisitorContinueKind {
        let value = node.representedLiteralValue ?? node.segments.map {
            $0.as(StringSegmentSyntax.self)?.content.text ?? "{…}"
        }.joined()
        guard value.unicodeScalars.contains(where: { $0.properties.isAlphabetic }) else {
            return .visitChildren
        }
        var child = Syntax(node)
        var parent = node.parent
        var scope = [String](), guards = [String](), wrappers = [String]()
        var preview = false, finished = false
        var call = "", label = ""
        while let p = parent {
            defer { child = p; parent = p.parent }
            if let condition = p.as(IfConfigClauseSyntax.self) { guards.append(branch(condition)) }
            if let macro = p.as(MacroExpansionExprSyntax.self), macro.macroName.text == "Preview" { preview = true }
            if let macro = p.as(MacroExpansionDeclSyntax.self), macro.macroName.text == "Preview" { preview = true }
            if let type = p.as(StructDeclSyntax.self) { scope.append(type.name.text) }
            if let type = p.as(ClassDeclSyntax.self) { scope.append(type.name.text) }
            if let type = p.as(EnumDeclSyntax.self) { scope.append(type.name.text) }
            if let type = p.as(ExtensionDeclSyntax.self) { scope.append(type.extendedType.trimmedDescription) }
            if let fn = p.as(FunctionDeclSyntax.self) { scope.append(fn.name.text) }
            if let binding = p.as(PatternBindingSyntax.self) { scope.append(binding.pattern.trimmedDescription) }
            if !finished && (p.is(FunctionDeclSyntax.self) || p.is(VariableDeclSyntax.self) || p.is(ClosureExprSyntax.self)) {
                if call.isEmpty { return .visitChildren }
                finished = true
            }
            guard !finished else { continue }
            if let argument = p.as(LabeledExprSyntax.self) { label = argument.label?.text ?? "" }
            guard let invocation = p.as(FunctionCallExprSyntax.self) else { continue }
            // A modifier does not display literals from its receiver.
            let expr = invocation.calledExpression
            if expr.id == child.id { continue }
            var name = expr.as(MemberAccessExprSyntax.self)?.declName.baseName.text
                ?? expr.as(DeclReferenceExprSyntax.self)?.baseName.text ?? ""
            if name == "init", let base = expr.as(MemberAccessExprSyntax.self)?.base {
                name = base.as(MemberAccessExprSyntax.self)?.declName.baseName.text ?? base.trimmedDescription
            }
            if native.contains(name) || name.hasPrefix("BT") {
                call = name
                finished = true
            } else if !name.isEmpty {
                wrappers.append(name)
            }
        }
        if !call.isEmpty {
            hits.append(Hit(file: file, line: locations.location(for: node.positionAfterSkippingLeadingTrivia).line,
                            call: call, parameter: label, value: value, scope: scope.reversed().joined(separator: "."),
                            guards: guards.reversed(), preview: preview, wrappers: wrappers))
        }
        return .visitChildren
    }
}

let encoder = JSONEncoder()
encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
for file in CommandLine.arguments.dropFirst() {
    let tree = Parser.parse(source: try String(contentsOfFile: file, encoding: .utf8))
    guard !tree.hasError else {
        FileHandle.standardError.write(Data((file + " contains syntax errors\n").utf8))
        exit(1)
    }
    let visitor = DisplayVisitor(file: file, tree: tree)
    visitor.walk(tree)
    for hit in visitor.hits {
        print(String(decoding: try encoder.encode(hit), as: UTF8.self))
    }
}
