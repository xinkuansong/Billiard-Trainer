import XCTest
import SwiftUI
@testable import CuePhys

final class CueGridTests: XCTestCase {
    private let english = CueGridText(language: .english)

    func test_repetition_compactNumbers_keepTrueShotPositionAndSpokenScore() {
        let sets = [1, 2, 3, 10, 15].map {
            DrillSetData(id: $0 + 10, madeBalls: 2, mode: .repetition, shotIndex: $0)
        }
        let column = CueGridText.Column(sets: sets)
        XCTAssertEqual(english.heading(column), "Shot")
        let rows = sets.map { english.row($0, ordinal: 7, column: column) }
        XCTAssertEqual(rows.map(\.number), ["1", "2", "3", "10", "15"])
        XCTAssertTrue(rows.allSatisfy { $0.unit == nil })
        XCTAssertEqual(english.score(sets[1], row: rows[1]), "Shot 2, 2/15 shots")
        XCTAssertEqual(english.score(sets[2], row: rows[2]), "Shot 3, 2/15 shots")
    }

    func test_mixedModes_keepUnitOnEachRowAndUseCorrectOrdinalSource() {
        let sets = [
            DrillSetData(id: 13, mode: .repetition),
            DrillSetData(id: 14, mode: .sequence, shotIndex: 8),
            DrillSetData(id: 15, shotIndex: 5)
        ]
        let column = CueGridText.Column(sets: sets)
        XCTAssertEqual(column, .mixed)
        let rows = sets.map { english.row($0, ordinal: 2, column: column) }
        XCTAssertEqual(rows.map(\.unit), ["Shot", "Run", "Set"])
        XCTAssertEqual(rows.map(\.name), ["Shot 2", "Run 2", "Set 15"])
        XCTAssertEqual(rows.map(\.number), ["2", "2", "15"])
        XCTAssertEqual(english.heading(.init(sets: [sets[1]])), "Run")
        XCTAssertEqual(english.heading(.init(sets: [])), "Set")
    }

    func test_displayLanguage_preservesZeroFullScoreAndOriginalFormation() {
        let set = DrillSetData(id: 9, formationToken: "manual02", formationName: "练习 slow",
                               mode: .repetition, shotIndex: 10, isFormationLocked: true)
        for (language, expected) in [(CueLanguage.simplified, "杆10, 0/15球"),
                                     (.traditional, "桿10, 0/15球"), (.english, "Shot 10, 0/15 shots")] {
            let copy = CueGridText(language: language)
            let row = copy.row(set, ordinal: 1, column: .shot)
            XCTAssertEqual(copy.score(set, row: row), expected)
            XCTAssertTrue(copy.formationLabel(set, name: set.formationName).contains("练习 slow"))
            var completed = set
            completed.madeBalls = 15
            XCTAssertTrue(copy.score(completed, row: row).contains("15/15"))
        }
        let single = DrillSetData(id: 3, madeBalls: 1, targetBalls: 1)
        let row = english.row(single, ordinal: 1, column: .set)
        XCTAssertEqual(english.score(single, row: row), "Set 3, 1/1 shot")
    }

    func test_cardInputs_followDisplayedShotOrRunAndKeepSetIdentitySeparate() {
        let shot = DrillSetData(id: 12, mode: .repetition, shotIndex: 3)
        let run = DrillSetData(id: 13, mode: .sequence, shotIndex: 8)
        for (language, made, total) in [(CueLanguage.simplified, "杆3进球", "遍2总球"),
                                         (.traditional, "桿3進球", "遍2總球"),
                                         (.english, "Shot 3, Made", "Run 2, Total")] {
            let copy = CueGridText(language: language)
            let shotRow = copy.row(shot, ordinal: 1, column: .mixed)
            let runRow = copy.row(run, ordinal: 2, column: .mixed)
            XCTAssertEqual(copy.fieldName(shotRow, title: copy.made), made)
            XCTAssertEqual(copy.fieldName(runRow, title: copy.total), total)
            let untyped = DrillSetData(id: 14)
            let setRow = copy.row(untyped, ordinal: 1, column: .set)
            XCTAssertEqual(copy.fieldName(setRow, title: copy.made), copy.fieldName(14, title: copy.made))
        }
    }

    func test_keyboardAndInputLabels_preserveSimplifiedAndLocalizeCandidateLanguages() {
        let languages = [CueLanguage.simplified, .traditional, .english].map(CueGridText.init)
        XCTAssertEqual(languages.map(\.hideKeyboard), ["收起键盘", "收起鍵盤", "Hide keyboard"])
        XCTAssertEqual(languages.map(\.confirmSetHint), [
            "确认成绩并完成本组", "確認成績並完成本組", "Confirms the score and completes this set."
        ])
        XCTAssertEqual(languages.map(\.deleteKey), ["删除", "刪除", "Delete"])
        XCTAssertEqual(languages.map { $0.fieldName(3, title: $0.made) }, ["第3组进球", "第3組進球", "Set 3, Made"])
        XCTAssertEqual(languages.map { $0.fieldName(3, title: $0.total) }, ["第3组总球", "第3組總球", "Set 3, Total"])
    }

    @MainActor
    func test_cardInputs_fitFourDigitsAtMaximumAccessibilitySizeAndExplainCompletion() throws {
        func descendants(of view: UIView) -> [UIView] {
            view.subviews.flatMap { [$0] + descendants(of: $0) }
        }

        let window = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows).first(where: \.isKeyWindow))
        let set = DrillSetData(id: 12, madeBalls: 8888, targetBalls: 9999, mode: .repetition, shotIndex: 3)
        for language in CueLanguage.allCases {
            let copy = CueGridText(language: language)
            let grid = BTSetInputGrid(sets: .constant([set]), onAddSet: {}, onComplete: { _ in },
                                      onDeleteSet: { _ in }, showSetTimer: true, showSuccessRate: true)
                .padding(.horizontal, Spacing.lg)
                .frame(width: 375)
                .environment(\.cueLanguage, language)
                .dynamicTypeSize(.accessibility5)
            let host = UIHostingController(rootView: grid)
            host.view.frame = CGRect(x: 0, y: 0, width: 375, height: 667)
            window.addSubview(host.view)
            defer { host.view.removeFromSuperview() }
            host.view.layoutIfNeeded()

            let fields = descendants(of: host.view).compactMap { $0 as? UITextField }
            for (id, value) in [("setInputMade.12", "8888"), ("setInputTotal.12", "9999")] {
                let field = try XCTUnwrap(fields.first { $0.accessibilityIdentifier == id })
                XCTAssertEqual(field.text, value)
                let font = try XCTUnwrap(field.font)
                XCTAssertGreaterThan(font.pointSize, UIFont.preferredFont(forTextStyle: .headline,
                    compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)).pointSize)
                let available = field.editingRect(forBounds: field.bounds)
                XCTAssertGreaterThanOrEqual(available.width, (value as NSString).size(withAttributes: [.font: font]).width)
                XCTAssertGreaterThanOrEqual(field.bounds.height, max(44, font.lineHeight))
                let keyboard = try XCTUnwrap(field.inputView)
                let confirm = try XCTUnwrap(descendants(of: keyboard).first {
                    $0.accessibilityIdentifier == "setNumberKeyboard.完成"
                })
                XCTAssertEqual(confirm.accessibilityLabel, copy.hideKeyboard)
                XCTAssertEqual(confirm.accessibilityHint, copy.confirmSetHint)
            }
        }
    }
}
