import XCTest
import SwiftUI
@testable import CuePhys

final class CueGridTests: XCTestCase {
    private let english = CueGridText(language: .english)

    @MainActor
    func testRackProgressKeepsSetIdentityAfterDeletion() {
        let vm = ActiveTrainingViewModel(mode: .free)
        defer { vm.cleanup() }
        vm.drills = [ActiveDrill(drillId: "drill_c065", nameZh: "单人练习", sets: 8,
                                 ballsPerSet: 15, category: "combined", subcategory: "ghostGame")]
        vm.drillSetsData = [[DrillSetData(id: 8)]]
        XCTAssertEqual(vm.currentSetProgressText(language: .english), "Set 8")
        XCTAssertEqual(vm.currentSetProgressText(language: .traditional), "第 8 組")
        XCTAssertEqual(vm.currentSetProgressText, "第 8 组")
    }

    @MainActor
    func testProgressTracksActualPositionAfterEditingSets() throws {
        let access = ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false })
        let vm = ActiveTrainingViewModel(mode: .free, access: access)
        defer { vm.cleanup() }
        vm.addDrill(try XCTUnwrap(DrillContentService.decodeDrillFromBundle(id: "drill_c060")))
        XCTAssertEqual(vm.currentSetProgressText(language: .english), "Shot 1 of 8")
        vm.deleteSet(drillIndex: 0, setIndex: 0)
        XCTAssertEqual(vm.currentSetProgressText, "杆2")
        XCTAssertEqual(vm.currentSetProgressText(language: .traditional), "桿2")
        XCTAssertEqual(vm.currentSetProgressText(language: .english), "Shot 2")
        for _ in 0..<6 { vm.deleteSet(drillIndex: 0, setIndex: 0) }
        XCTAssertEqual(vm.currentSetProgressText(language: .english), "Shot 8")
        let choice = try XCTUnwrap(vm.addSetChoices(at: 0).first)
        vm.addSet(drillIndex: 0, choice: choice, shotIndex: 3)
        vm.deleteSet(drillIndex: 0, setIndex: 0)
        XCTAssertEqual(vm.currentSetProgressText(language: .english), "Shot 3")
        XCTAssertEqual(vm.drillSetsData.first?.first?.id, 9)
    }

    @MainActor
    func testRepeatedShotAndRemainingLayoutsRetainTheirIdentity() throws {
        let access = ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false })
        let vm = ActiveTrainingViewModel(mode: .free, access: access)
        defer { vm.cleanup() }
        vm.addDrill(try XCTUnwrap(DrillContentService.decodeDrillFromBundle(id: "drill_c022")))
        guard vm.drillSetsData.first?.count == 7 else { return XCTFail("Missing c022 layouts") }
        vm.drillSetsData[0][0].isCompleted = true
        XCTAssertEqual(vm.currentSetProgressText, "球形 1/2 · 杆1 · 第 2/5 组")
        XCTAssertEqual(vm.currentSetProgressText(language: .traditional), "球形 1/2 · 桿1 · 第 2/5 組")
        XCTAssertEqual(vm.currentSetProgressText(language: .english), "Layout 1 of 2 · Shot 1 · Set 2 of 5")
        for _ in 0..<5 { vm.deleteSet(drillIndex: 0, setIndex: 0) }
        XCTAssertEqual(vm.currentSetProgressText(language: .english), "Layout 2 · Shot 1 · Set 1 of 2")
        vm.addDrill(try XCTUnwrap(DrillContentService.decodeDrillFromBundle(id: "drill_c056")))
        vm.currentDrillIndex = 1
        vm.deleteSet(drillIndex: 1, setIndex: 0)
        XCTAssertTrue(vm.currentSetProgressText(language: .english).hasPrefix("Layout 2 · "))
        vm.deleteSet(drillIndex: 1, setIndex: 0)
        XCTAssertTrue(vm.currentSetProgressText(language: .english).hasPrefix("Layout 3 · "))
    }

    func testCueBallReturnCountsSuccessWithoutPocketingAndKeepsShotUnits() {
        for language in [CueLanguage.simplified, .traditional, .english] {
            let copy = CueGridText(language: language, unitLabel: "球", drillID: "drill_c022")
            XCTAssertEqual(copy.made, language == .english ? "Success" : "成功")
            XCTAssertEqual(copy.runningScore(made: 1, target: 105),
                           language == .english ? "Successes 1/105 shots" : "成功 1/105球")
            XCTAssertEqual(copy.unitLabel, "球")
            for id in ["drill_c010", "legacy", nil] {
                let ordinary = CueGridText(language: language, unitLabel: "球", drillID: id)
                XCTAssertTrue(ordinary.countsPocketedBalls)
                XCTAssertNotEqual(ordinary.made, copy.made)
            }
        }
    }

    func testStraightReturnInvalidScoreUsesSameMeaningAsColumn() {
        let row = DrillSetData(id: 1, madeBalls: 2, targetBalls: 1)
        let copy = CueGridText(language: .simplified, unitLabel: "球", drillID: "drill_c022")
        XCTAssertEqual(row.scoreError(using: copy), "成功数不能大于总数（1）")
        XCTAssertEqual(row.scoreError(in: .simplified, unitLabel: "球"), "进球数不能大于总数（1）")
        XCTAssertEqual(row.scoreError(in: .simplified, unitLabel: "legacy"), "进球数不能大于总数（1）")
    }

    func testCardScoresDistinguishEqualTotalsByScoringUnit() {
        for (unit, singular, plural) in [("球", "shot", "shots"), ("局", "rack", "racks"), ("次", "attempt", "attempts")] {
            for language in [CueLanguage.simplified, .traditional, .english] {
                let copy = CueGridText(language: language, unitLabel: unit)
                XCTAssertEqual(copy.cardScore(made: 0, target: 1), "0/1" + (language == .english ? " " + singular : unit))
                XCTAssertEqual(copy.cardScore(made: 3, target: 120), "3/120" + (language == .english ? " " + plural : unit))
            }
        }
        XCTAssertEqual(CueGridText(language: .english, unitLabel: "frame").cardScore(made: 0, target: 0), "0/0 frame")
    }

    func testScoringUnitIsIndependentOfRowOrdinalAndInputDraft() {
        let rack = DrillSetData(id: 3, madeBalls: 1, targetBalls: 1)
        let attempt = DrillSetData(id: 8, madeBalls: 2, targetBalls: 5, mode: .repetition, shotIndex: 4)
        let cases: [(CueLanguage, String, String, String, String)] = [
            (.simplified, "成功", "总数", "第3组, 1/1局", "杆4, 2/5次"),
            (.traditional, "成功", "總數", "第3組, 1/1局", "桿4, 2/5次"),
            (.english, "Success", "Total", "Set 3, 1/1 rack", "Shot 4, 2/5 attempts")
        ]
        for (language, made, total, rackScore, attemptScore) in cases {
            let racks = CueGridText(language: language, unitLabel: "局")
            let attempts = CueGridText(language: language, unitLabel: "次")
            XCTAssertEqual(racks.made, made)
            XCTAssertEqual(attempts.total, total)
            XCTAssertEqual(racks.score(rack, row: racks.row(rack, ordinal: 1, column: .set)), rackScore)
            XCTAssertEqual(attempts.score(attempt, row: attempts.row(attempt, ordinal: 1, column: .shot)), attemptScore)
        }
        let attempts = CueGridText(language: .english, unitLabel: "次")
        var draft = attempt
        draft.editTarget("１")
        let row = attempts.row(draft, ordinal: 1, column: .shot)
        XCTAssertEqual(attempts.score(draft, row: row), "Shot 4, 2/１ attempt")
        XCTAssertEqual(draft.scoreError(in: .simplified, unitLabel: "次"), "成功数不能大于总数（1）")
        XCTAssertEqual(draft.targetBalls, 5)
        XCTAssertEqual(draft.madeBalls, 2)
        XCTAssertEqual(attempts.runningScore(made: 2, target: 5), "Successes 2/5 attempts")
        let racks = CueGridText(language: .english, unitLabel: "局")
        XCTAssertEqual(racks.runningScore(made: 1, target: 3), "Successes 1/3 racks")
        XCTAssertEqual(english.runningScore(made: 2, target: 15), "Shots made 2/15")
    }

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
    func testAppearancePillsFitAcrossWidths() {
        // Settings applies two horizontal insets on each side of the options.
        let inset = 4 * Spacing.lg
        let wide: CGFloat = 375 - inset
        let narrow: CGFloat = 320 - inset
        let modes = AppearanceMode.allCases
        for language in CueLanguage.allCases {
            for selected in modes {
                let pills = BTTogglePillGroup(options: modes, selected: .constant(selected)) { mode in
                    switch mode {
                    case .system: language.text(.automatic)
                    case .light: language.text(.light)
                    case .dark: language.text(.dark)
                    }
                }
                .environment(\.cueLanguage, language)
                .dynamicTypeSize(.large)
                let host = UIHostingController(rootView: pills)
                host.safeAreaRegions = []
                let context = "\(language.rawValue) / \(selected.rawValue)"

                func measure(_ width: CGFloat, stacked: Bool) -> CGSize {
                    let size = host.sizeThatFits(in: CGSize(width: width, height: 667))
                    let message = "\(context) width \(width), measured \(size)"
                    print("Appearance pills", message)
                    XCTAssertGreaterThanOrEqual(size.width, 44, message)
                    XCTAssertLessThanOrEqual(size.width, width + 0.5, message)
                    if stacked {
                        XCTAssertGreaterThanOrEqual(size.height, 44 * CGFloat(modes.count), message)
                    } else {
                        XCTAssertGreaterThanOrEqual(size.height, 44, message)
                        XCTAssertLessThan(size.height, 2 * 44, message)
                    }
                    return size
                }

                // The selected label has a different font weight. Measure each
                // row's intrinsic width before testing both sides of its break.
                let row = measure(wide, stacked: false)
                _ = measure(row.width + 1, stacked: false)
                _ = measure(row.width - 1, stacked: true)
                _ = measure(narrow, stacked: language == .english)
                let restored = measure(wide, stacked: false)
                XCTAssertEqual(restored.width, row.width, accuracy: 0.5, context)
                XCTAssertEqual(restored.height, row.height, accuracy: 0.5, context)
            }
        }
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
