import SwiftUI
import UIKit

// MARK: - Data Model

struct DrillSetData: Identifiable {
    let id: Int
    var madeBalls: Int
    var targetBalls: Int
    /// A partial total (e.g. the 1 in 15 → 12) never replaces a valid score.
    /// Kept in the live session so minimizing or changing language doesn't lose it.
    var targetDraft: String?

    var displayedTarget: String { targetDraft ?? String(targetBalls) }
    var hasInvalidScore: Bool {
        targetDraft != nil || targetBalls <= 0 || madeBalls < 0 || madeBalls > targetBalls
    }

    mutating func editTarget(_ text: String) {
        guard let count = TrainingIntegerInput.parse(text), count > 0, count >= madeBalls else {
            targetDraft = text
            return
        }
        targetDraft = nil
        targetBalls = count
    }

    func scoreError(in language: CueLanguage, unitLabel: String = "球") -> String? {
        scoreError(using: CueGridText(language: language, unitLabel: unitLabel))
    }

    func scoreError(using copy: CueGridText) -> String? {
        guard hasInvalidScore else { return nil }
        let language = copy.language
        let knownUnit = copy.unitLabel == "球" || CueScoreText.isNonBall(copy.unitLabel)
        let score = CueScoreText(language: language, includesNonBallScores: knownUnit && !copy.countsPocketedBalls)
        if madeBalls < 0 { return score.invalid }
        if displayedTarget.isEmpty { return language.text(.historyTargetInvalid) }
        guard let count = TrainingIntegerInput.parse(displayedTarget) else {
            return language.text(.historyTotalOverflow)
        }
        if count <= 0 { return language.text(.historyTargetInvalid) }
        if count < madeBalls { return score.tooHigh(count) }
        return language.text(.historyTotalOverflow)
    }
    var isCompleted: Bool
    var isWarmup: Bool
    var duration: TimeInterval?

    // Preserve the measured interval for activity detection. The grid and history share whole seconds.
    var durationSeconds: Int? { duration.map { Int($0.rounded()) } }

    var completedTimeText: String? {
        guard isCompleted, let seconds = durationSeconds else { return nil }
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    /// 本组打的是哪个球形（契约 §4.1）。单球形 drill 为 nil。
    var formationToken: String?
    /// 球形显示名，随组次一起快照落库（契约 §6.5）。
    var formationName: String?
    /// 本组训练模式：重复型一组 = 重复某一杆（行标签「杆N」）；
    /// 走位链一组 = 整链一遍（行标签「遍N」）。nil 时回落纯组号。
    var mode: DrillContent.DoseMode?
    /// 重复型：本组重复的是序列第几杆（1-based）。展示层信息，不落库；
    /// nil 时行标签回落分节内序号。走位链 / 无模式恒为 nil。
    var shotIndex: Int?
    /// 计划自带组的球形是既定事实，不可改选（v34 后续）；手动新增组保持可选。
    var isFormationLocked: Bool

    init(id: Int, madeBalls: Int = 0, targetBalls: Int = 15, isCompleted: Bool = false, isWarmup: Bool = false, duration: TimeInterval? = nil,
         formationToken: String? = nil, formationName: String? = nil, mode: DrillContent.DoseMode? = nil,
         shotIndex: Int? = nil, isFormationLocked: Bool = false) {
        self.id = id
        self.madeBalls = madeBalls
        self.targetBalls = targetBalls
        self.isCompleted = isCompleted
        self.isWarmup = isWarmup
        self.duration = duration
        self.formationToken = formationToken
        self.formationName = formationName
        self.mode = mode
        self.shotIndex = shotIndex
        self.isFormationLocked = isFormationLocked
    }
}

/// 「添加一组」的可选目标（v34 后续）：多球形 drill 先选球形，重复型再选第几杆；
/// 走位链一组 = 整链一遍，无杆数维度。
struct DrillAddSetChoice: Identifiable {
    /// 球形 token；单球形 drill 为 nil（契约 §4.1，落库同口径）。
    let token: String?
    /// 球形显示名（快照落库用）；单球形为 nil。
    let name: String?
    let mode: DrillContent.DoseMode?
    /// 序列杆数：重复型 = 可选位置数；走位链仅作展示参考。
    let shotCount: Int
    /// 该球形一组的默认目标球数。
    let targetBalls: Int
    /// 序号制展示名（「球形N」，来自 `DrillTryoutFormation.displayName` 映射）；
    /// nil 回落原始名短标签。
    var displayName: String? = nil

    var id: String { token ?? "_single" }

    /// 菜单短标签（「球形1」式）。
    var menuLabel: String { menuLabel(in: .simplified) }

    func menuLabel(in language: CueLanguage) -> String {
        if let displayName { return currentLayoutLabel(displayName, in: language) }
        guard let name else { return "本球形" }
        return DrillFormationOption(token: token ?? "", name: name).shortLabel
    }
}

/// 录入时可选的球形（来自 `DrillTryoutBoardStore.formations(for:)`）。
struct DrillFormationOption: Identifiable, Hashable, Sendable {
    let token: String
    let name: String
    /// 序号制展示名（「球形N」，来自 `DrillTryoutFormation.displayName` 映射）；
    /// nil 回落原始名短标签。
    var displayName: String? = nil

    var id: String { token }

    /// 列表用短标签：序列名形如「中袋角度精准 · 球形2」，取「·」后一段避免撑爆行宽。
    var shortLabel: String {
        guard let tail = name.split(separator: "·").last, name.contains("·") else { return name }
        return tail.trimmingCharacters(in: .whitespaces)
    }

    /// 用户可见标签：优先序号制映射名。
    var displayLabel: String { displayLabel(in: .simplified) }

    func displayLabel(in language: CueLanguage) -> String {
        guard let displayName else { return shortLabel }
        return currentLayoutLabel(displayName, in: language)
    }
}

// Only the generated displayName from DrillTryoutBoardStore carries an ordinal.
// A recorded name can contain exactly the same characters. Never parse that field.
private func currentLayoutLabel(_ generated: String, in language: CueLanguage) -> String {
    guard language != .simplified, generated.hasPrefix("球形"),
          let ordinal = Int(generated.dropFirst(2)), ordinal > 0,
          generated == "球形\(ordinal)" else { return generated }
    return language.countText(.planDetailLayout, ordinal)
}

/// 展示层球形名映射：优先按 token 命中 `options` 的序号制映射名；
/// 命不中（旧快照 / 选项缺失）回落落库原始名的短标签。
func formationDisplayLabel(
    token: String?, name: String?, options: [DrillFormationOption], language: CueLanguage = .simplified
) -> String? {
    if let token, let hit = options.first(where: { $0.token == token }) {
        return hit.displayLabel(in: language)
    }
    guard let name else { return nil }
    return DrillFormationOption(token: "", name: name).shortLabel
}

// MARK: - Score grid display text

/// Presentation only. Missing and unknown legacy units retain the original wording.
struct CueScoreText {
    let language: CueLanguage
    let includesNonBallScores: Bool

    static func isNonBall(_ unit: String) -> Bool { unit == "局" || unit == "次" }

    /// Qualify only known, consistent snapshots. Never consult the current drill for historical data.
    private func recordedUnit(_ units: [String]) -> String? {
        guard includesNonBallScores, let unit = units.first,
              unit == "球" || Self.isNonBall(unit), units.allSatisfy({ $0 == unit }) else { return nil }
        return unit
    }

    func recordedScore(made: Int, target: Int, units: [String]) -> String {
        guard let unit = recordedUnit(units) else { return "\(made)/\(target)" }
        return CueGridText(language: language, unitLabel: unit).cardScore(made: made, target: target)
    }

    func unitHeading(_ units: [String]) -> String? {
        guard let unit = recordedUnit(units) else { return nil }
        return CueGridText(language: language, unitLabel: unit).unitName(singular: false)
    }

    private var neutral: Bool { language == .simplified && includesNonBallScores }

    var metric: String { neutral ? "成功数" : language.text(.historyShotsMade) }
    var heading: String { neutral ? "成功" : language.text(.historyMadeColumn) }
    var invalid: String { neutral ? "成功数需为 0 或正整数" : language.text(.historyMadeInvalid) }

    func total(_ count: Int) -> String {
        neutral ? "累计成功数 \(count)" : language.historyNumber(.historyTotalMade, count)
    }

    func field(_ number: Int) -> String {
        neutral ? "第\(number)组成功数" : language.historyNumber(.historyMadeLabel, number)
    }

    func tooHigh(_ target: Int) -> String {
        neutral ? "成功数不能大于总数（\(target)）" : language.historyNumber(.historyMadeTooHigh, target)
    }
}

/// Display only. Keep shot positions, section ordinals and persistent set IDs distinct.
struct CueGridText {
    let language: CueLanguage
    let unitLabel: String
    let countsPocketedBalls: Bool

    init(language: CueLanguage) {
        self.init(language: language, unitLabel: "球")
    }

    init(language: CueLanguage, unitLabel: String, drillID: String? = nil) {
        self.language = language
        self.unitLabel = unitLabel
        // The straight-return drill scores the cue ball's path. Its stored unit stays 球.
        self.countsPocketedBalls = unitLabel == "球" && drillID != "drill_c022"
    }

    func localized(_ simplified: String, _ traditional: String, _ english: String) -> String {
        switch language {
        case .simplified: simplified
        case .traditional: traditional
        case .english: english
        }
    }

    var made: String {
        countsPocketedBalls ? localized("进球", "進球", "Made") : localized("成功", "成功", "Success")
    }
    var total: String {
        unitLabel == "球" ? localized("总球", "總球", "Total") : localized("总数", "總數", "Total")
    }
    var formation: String { localized("球形", "球形", "Layout") }
    var time: String { localized("时间", "時間", "Time") }
    var rate: String { localized("成功率", "成功率", "Success rate") }
    var add: String { localized("添加一组", "新增一組", "Add a set") }
    var more: String { localized("更多操作", "更多操作", "More actions") }
    var hideKeyboard: String { localized("收起键盘", "收起鍵盤", "Hide keyboard") }
    var confirmSetHint: String {
        localized("确认成绩并完成本组", "確認成績並完成本組", "Confirms the score and completes this set.")
    }
    var deleteKey: String { localized("删除", "刪除", "Delete") }

    enum Column: Equatable {
        case shot, run, set, mixed

        init(mode: DrillContent.DoseMode?) {
            switch mode {
            case .repetition: self = .shot
            case .sequence: self = .run
            case .none: self = .set
            }
        }

        init(sets: [DrillSetData]) {
            guard let first = sets.first else { self = .set; return }
            self = sets.allSatisfy { $0.mode == first.mode } ? Column(mode: first.mode) : .mixed
        }

        var title: String {
            switch self {
            case .shot: "Shot"
            case .run: "Run"
            case .set: "Set"
            case .mixed: "#"
            }
        }
    }

    func heading(_ column: Column) -> String {
        localized("组", "組", column.title)
    }

    func shot(_ number: Int) -> String {
        localized("杆\(number)", "桿\(number)", "Shot \(number)")
    }

    func setName(_ id: Int) -> String {
        localized("第\(id)组", "第\(id)組", "Set \(id)")
    }

    func fieldName(_ id: Int, title: String) -> String {
        setName(id) + (language == .english ? ", " : "") + title
    }

    func fieldName(_ row: Row, title: String) -> String {
        row.name + (language == .english ? ", " : "") + title
    }

    struct Row {
        let unit: String?
        let number: String
        let name: String
    }

    func row(_ set: DrillSetData, ordinal: Int, column: Column) -> Row {
        let index: Int
        let name: String
        switch set.mode {
        case .repetition:
            index = set.shotIndex ?? ordinal
            name = shot(index)
        case .sequence:
            index = ordinal
            name = localized("遍\(index)", "遍\(index)", "Run \(index)")
        case .none:
            index = set.id
            name = setName(index)
        }
        let unit = language == .english && column == .mixed ? Column(mode: set.mode).title : nil
        return Row(unit: unit, number: String(index), name: name)
    }

    func score(_ set: DrillSetData, row: Row) -> String {
        "\(row.name), " + quantity(made: set.madeBalls, target: set.displayedTarget)
    }

    func cardScore(made: Int, target: Int) -> String {
        quantity(made: made, target: String(target))
    }

    // Shot positions and run numbers identify a row, not the unit of its score.
    private func quantity(made: Int, target: String) -> String {
        let score = "\(made)/\(target)"
        guard language == .english else { return score + unitLabel }
        return score + " " + unitName(singular: TrainingIntegerInput.parse(target) == 1)
    }

    func unitName(singular: Bool) -> String {
        guard language == .english else { return unitLabel }
        let unit: String
        switch unitLabel {
        case "球": unit = singular ? "shot" : "shots"
        case "局": unit = language.text(singular ? .statsRackOne : .statsRacks)
        case "次": unit = language.text(singular ? .statsAttemptOne : .statsAttempts)
        default: unit = unitLabel
        }
        return unit
    }

    func runningScore(made: Int, target: Int) -> String {
        if countsPocketedBalls { return language.progress(.totalMade, index: made, count: target) }
        return localized("成功 ", "成功 ", "Successes ") + cardScore(made: made, target: target)
    }

    func formationLabel(_ set: DrillSetData, name: String?) -> String {
        let value = name ?? localized("未选择", "未選擇", "Not selected")
        let preset = set.isFormationLocked ? localized("（预设）", "（預設）", " (preset)") : ""
        return setName(set.id) + localized("球形：", "球形：", ", layout: ") + value + preset
    }
}

// MARK: - BTSetInputGrid

struct BTSetInputGrid: View {
    struct ScoreRowID: Hashable { let value: Int }
    var revealScore: (ScoreRowID) -> Void = { _ in }

    @Binding var sets: [DrillSetData]
    var unitLabel: String = "球"
    var drillID: String? = nil
    var onAddSet: () -> Void
    var onComplete: (Int) -> Void
    var onDeleteSet: ((Int) -> Void)? = nil
    var showSetTimer: Bool = false
    var showSuccessRate: Bool = false
    /// 多球形 drill 的可选球形；为空表示单球形，不出球形列。
    var formationOptions: [DrillFormationOption] = []
    /// v34 R12：多球形时按球形插入分节头。
    var sectionByFormation: Bool = false
    /// 「添加一组」的结构化选项（球形 × 杆）；非空时加号出菜单，
    /// 选择结果走 `onAddSetChoice`。为空回落 `onAddSet` 直接追加。
    var addSetChoices: [DrillAddSetChoice] = []
    /// (choice, shotIndex)：重复型带选中的杆号；走位链 / 无模式为 nil。
    var onAddSetChoice: ((DrillAddSetChoice, Int?) -> Void)? = nil

    @Environment(\.cueLanguage) private var language
    private var copy: CueGridText { CueGridText(language: language, unitLabel: unitLabel, drillID: drillID) }

    @Environment(\.dynamicTypeSize) private var typeSize

    private var activeIndex: Int? {
        sets.firstIndex(where: { !$0.isCompleted })
    }

    /// 连续同 token 分组；仅当存在 ≥2 种球形时才出分节头。
    private var formationSections: [(title: String?, indices: [Int])] {
        guard !sets.isEmpty else { return [] }
        let keys = sets.map { $0.formationToken ?? "" }
        let distinct = Set(keys.filter { !$0.isEmpty })
        let shouldSection = sectionByFormation && distinct.count > 1

        var sections: [(String?, [Int])] = []
        var currentKey: String?
        var currentIndices: [Int] = []
        var sectionOrdinal = 0

        for (index, set) in sets.enumerated() {
            let key = set.formationToken ?? ""
            if currentKey == nil {
                currentKey = key
                currentIndices = [index]
                sectionOrdinal = 1
            } else if key == currentKey {
                currentIndices.append(index)
            } else {
                sections.append((shouldSection ? sectionTitle(token: currentKey!, name: sets[currentIndices[0]].formationName, ordinal: sectionOrdinal) : nil, currentIndices))
                sectionOrdinal += 1
                currentKey = key
                currentIndices = [index]
            }
        }
        if !currentIndices.isEmpty {
            let title: String? = shouldSection
                ? sectionTitle(token: currentKey ?? "", name: sets[currentIndices[0]].formationName, ordinal: sectionOrdinal)
                : nil
            sections.append((title, currentIndices))
        }
        return sections
    }

    private func sectionTitle(token: String, name: String?, ordinal: Int) -> String {
        // 序号制映射名优先（token 命中选项）；旧快照回落落库原始名。
        if let mapped = formationDisplayLabel(token: token.isEmpty ? nil : token,
                                              name: name, options: formationOptions, language: language) {
            return mapped
        }
        if let name, !name.isEmpty { return name }
        return copy.localized("球形\(ordinal)", "球形\(ordinal)", "Layout \(ordinal)")
    }

    var body: some View {
        if typeSize.isAccessibilitySize {
            // A container identifier propagates to its children on older iOS.
            // Leave each card's fields and actions independently addressable.
            grid
        } else {
            grid.accessibilityIdentifier("setInputGrid")
        }
    }

    private var grid: some View {
        let column = CueGridText.Column(sets: sets)
        return VStack(spacing: 0) {
            if !typeSize.isAccessibilitySize {
                header(column)
                Divider().foregroundStyle(.btSeparator)
            }

            if sets.isEmpty {
                emptyState
            } else {
                ForEach(Array(formationSections.enumerated()), id: \.offset) { _, section in
                    VStack(spacing: 0) {
                        if let title = section.title {
                            formationSectionHeader(title)
                        }
                        ForEach(Array(section.indices.enumerated()), id: \.element) { ordinal, index in
                            let rowID = ScoreRowID(value: sets[index].id)
                            SetRow(
                                setData: $sets[index],
                                copy: copy,
                                rowState: rowState(for: index),
                                row: copy.row(sets[index], ordinal: ordinal + 1, column: column),
                                showSetTimer: showSetTimer,
                                showSuccessRate: showSuccessRate,
                                formationOptions: formationOptions,
                                revealScore: { revealScore(rowID) },
                                onComplete: { onComplete(index) },
                                onDelete: onDeleteSet != nil ? { onDeleteSet?(index) } : nil
                            )
                            .id(rowID)
                            if index < sets.count - 1 {
                                Divider()
                                    .foregroundStyle(.btSeparator)
                                    .padding(.leading, section.title == nil ? Spacing.lg : 0)
                            }
                        }
                    }
                }
            }

            addButton
        }
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
    }

    private func formationSectionHeader(_ title: String) -> some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: "square.stack.3d.up")
                .font(.btCaption2)
                .foregroundStyle(.btPrimary)
            Text(title)
                .font(typeSize.isAccessibilitySize ? .caption : .btCaption)
                .fixedSize(horizontal: false, vertical: true)
                .fontWeight(.semibold)
                .foregroundStyle(.btText)
            Spacer()
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.btPrimaryMuted)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("formationSectionHeader")
        .accessibilityLabel(copy.localized("分节 \(title)", "分節 \(title)", "Section \(title)"))
    }

    // MARK: - Header

    private func header(_ column: CueGridText.Column) -> some View {
        HStack(spacing: 0) {
            Text(copy.heading(column))
                .frame(width: 32)
            Text(copy.made)
                // With all five columns enabled, keep the final letter of
                // Success on the same line without narrowing the input below.
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
            Text(copy.total)
                .frame(maxWidth: .infinity)
            if !formationOptions.isEmpty {
                // 与列内容（左对齐的球形名）同一起点。
                Text(copy.formation)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if showSetTimer {
                Text(copy.time)
                    .frame(maxWidth: .infinity)
            }
            if showSuccessRate {
                Text(language == .english ? "Rate" : copy.rate)
                    .accessibilityLabel(Text(copy.rate))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity)
            }
            Image(systemName: "checkmark")
                .frame(width: 48)
                .accessibilityHidden(true)
            Image(systemName: "ellipsis")
                .frame(width: 44)
                .accessibilityHidden(true)
        }
        .font(.btCaption)
        .foregroundStyle(.btTextSecondary)
        .frame(minHeight: 36)
        .padding(.horizontal, Spacing.sm)
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: Spacing.sm) {
            Image(systemName: "tray")
                .font(.btStatNumber)
                .fontWeight(.regular)
                .foregroundStyle(.btTextTertiary)
            Text(copy.localized("还没有组数", "尚無組數", "No sets yet"))
                .font(typeSize.isAccessibilitySize ? .footnote : .btFootnote)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(.btTextSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.xxl)
    }

    // MARK: - Add Button

    /// 是否需要出选择菜单：任一选项存在杆数选择（重复型多杆）或有多个球形可选。
    private var needsAddMenu: Bool {
        guard onAddSetChoice != nil, !addSetChoices.isEmpty else { return false }
        if addSetChoices.count > 1 { return true }
        let only = addSetChoices[0]
        return only.mode == .repetition && only.shotCount > 1
    }

    @ViewBuilder
    private var addButton: some View {
        if needsAddMenu {
            Menu {
                if addSetChoices.count == 1, let only = addSetChoices.first {
                    // 单球形重复型：杆号直接平铺，不多包一层球形子菜单。
                    ForEach(1...max(1, only.shotCount), id: \.self) { shot in
                        Button(copy.shot(shot)) {
                            onAddSetChoice?(only, shot)
                        }
                    }
                } else {
                    ForEach(addSetChoices) { choice in
                        addMenuEntry(for: choice)
                    }
                }
            } label: {
                addButtonLabel
            }
            .buttonStyle(.plain)
            .accessibilityLabel(copy.add)
        } else {
            Button {
                // 单一无杆数维度的选项（如单球形走位链）直接落该选项，保留球形快照。
                if let choice = addSetChoices.first, let onAddSetChoice {
                    onAddSetChoice(choice, choice.mode == .repetition ? 1 : nil)
                } else {
                    onAddSet()
                }
            } label: {
                addButtonLabel
            }
            .buttonStyle(.plain)
            .accessibilityLabel(copy.add)
        }
    }

    private var addButtonLabel: some View {
        HStack(spacing: Spacing.xs) {
            Image(systemName: "plus")
            Text(copy.add)
        }
        .font(typeSize.isAccessibilitySize ? .callout : .btCallout)
        .foregroundStyle(.btPrimary)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, minHeight: 44)
        .padding(.vertical, typeSize.isAccessibilitySize ? Spacing.sm : 0)
        .contentShape(Rectangle())
    }

    /// 单个球形的菜单项：重复型出「杆1…杆N」子菜单（选打哪一杆）；
    /// 走位链一组 = 整链一遍，直接一项。
    @ViewBuilder
    private func addMenuEntry(for choice: DrillAddSetChoice) -> some View {
        let label = choice.name == nil && choice.displayName == nil
            ? copy.localized("本球形", "此球形", "This layout") : choice.menuLabel(in: language)
        if choice.mode == .repetition, choice.shotCount > 1 {
            Menu(label) {
                ForEach(1...choice.shotCount, id: \.self) { shot in
                    Button(copy.shot(shot)) {
                        onAddSetChoice?(choice, shot)
                    }
                }
            }
        } else {
            Button {
                onAddSetChoice?(choice, choice.mode == .repetition ? 1 : nil)
            } label: {
                if choice.mode == .sequence {
                    Text(copy.localized("\(label) · 整链一遍", "\(label) · 完整練習一遍", "\(label) · One full run"))
                } else {
                    Text(label)
                }
            }
        }
    }

    // MARK: - Row State

    enum RowState: Equatable {
        case completed, active, pending
    }

    func rowState(for index: Int) -> RowState {
        if sets[index].isCompleted { return .completed }
        if index == activeIndex { return .active }
        return .pending
    }
}

// MARK: - Set Row

private struct SetRow: View {
    @Binding var setData: DrillSetData
    let copy: CueGridText
    let rowState: BTSetInputGrid.RowState
    let row: CueGridText.Row
    let showSetTimer: Bool
    let showSuccessRate: Bool
    let formationOptions: [DrillFormationOption]
    let revealScore: () -> Void
    @State private var isEditingScore = false
    let onComplete: () -> Void
    var onDelete: (() -> Void)? = nil

    private var language: CueLanguage { copy.language }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var typeSize

    private var madeBallsText: Binding<String> {
        Binding(
            get: { setData.madeBalls > 0 ? "\(setData.madeBalls)" : "" },
            set: { newValue in
                guard let val = newValue.isEmpty ? 0 : TrainingIntegerInput.parse(newValue), val >= 0 else { return }
                var updated = setData
                updated.madeBalls = min(val, updated.targetBalls)
                if let draft = updated.targetDraft { updated.editTarget(draft) }
                setData = updated
            }
        )
    }

    private var targetBallsText: Binding<String> {
        Binding(
            get: { setData.displayedTarget },
            set: { setData.editTarget($0) }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if typeSize.isAccessibilitySize {
                scoreCard
            } else {
                compactRow
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel(rowAccessibilityLabel)
                    .accessibilityIdentifier("setInputRow.\(setData.id)")
            }
            if let issue = setData.scoreError(using: copy) {
                Text(verbatim: issue)
                    .font(.btCaption)
                    .foregroundStyle(.btDestructive)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Spacing.lg)
                    .padding(.bottom, Spacing.sm)
                    .accessibilityIdentifier("setInputError.\(setData.id)")
                    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                        if isEditingScore { revealScore() }
                    }
            }
        }
        // iOS keeps the text field visible, but the validation line can sit behind the number pad.
        .onChange(of: isEditingScore && setData.hasInvalidScore) { _, needsReveal in
            if needsReveal { revealScore() }
        }
        .background(rowState == .completed ? Color.btPrimary.opacity(0.06) : Color.clear)
        .overlay(alignment: .leading) {
            if rowState == .active {
                Rectangle()
                    .fill(Color.btPrimary)
                    .frame(width: 4)
            }
        }
        // F-AT-02: animate completed fill + active bar (driven by ViewModel withAnimation)
        .animation(BTMotion.easeFast, value: setData.isCompleted)
        .animation(BTMotion.easeFast, value: rowState)
    }

    private var compactRow: some View {
        HStack(spacing: 0) {
            setNumberColumn
            madeBallsColumn
            targetBallsColumn
            if !formationOptions.isEmpty {
                formationColumn
            }
            if showSetTimer {
                timerColumn
            }
            if showSuccessRate {
                successRateColumn
            }
            checkColumn
            menuColumn
        }
        .frame(minHeight: 48)
        .padding(.horizontal, Spacing.sm)
    }

    /// Each accessible-size row owns its labels. Keep the real inputs, their
    /// validation and keyboard, and the section's shot/run numbering.
    private var scoreCard: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            if setData.isWarmup {
                Text(copy.localized("热身", "熱身", "Warm-up"))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.btWarning)
                    .accessibilityHidden(true)
            }
            HStack(spacing: Spacing.xs) {
                Text(row.name)
                    .font(.headline)
                    .foregroundStyle(.btText)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(rowAccessibilityLabel)
                    .accessibilityIdentifier("setInputRow.\(setData.id)")
                Spacer(minLength: 0)
                checkColumn
                    .accessibilityIdentifier("setInputComplete.\(setData.id)")
                if onDelete != nil {
                    menuColumn
                        .accessibilityIdentifier("setInputMenu.\(setData.id)")
                }
            }

            // A longer heading may need more than half the row. Keep the inputs
            // aligned and stack the pair only if both full headings cannot fit.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: Spacing.md) {
                    scoreField(made: true, inline: true)
                    scoreField(made: false, inline: true)
                }
                VStack(spacing: Spacing.md) {
                    scoreField(made: true, inline: false)
                    scoreField(made: false, inline: false)
                }
            }
            if !formationOptions.isEmpty {
                formationColumn
            }
            if showSetTimer {
                metric(copy.time) { timerColumn }
            }
            if showSuccessRate {
                metric(copy.rate) { successRateColumn }
            }
        }
        .padding(Spacing.md)
        .accessibilityElement(children: .contain)
    }

    private func scoreField(made: Bool, inline: Bool) -> some View {
        let title = made ? copy.made : copy.total
        let color: Color = made ? .btText : .btTextSecondary
        return VStack(spacing: Spacing.xs) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.btTextSecondary)
                .fixedSize(horizontal: inline, vertical: true)
                .accessibilityHidden(true)
            if setData.isCompleted {
                Text(verbatim: String(made ? setData.madeBalls : setData.targetBalls))
                    .font(.headline)
                    .foregroundStyle(color)
                    .accessibilityHidden(true) // Header speaks both values.
            } else {
                SetNumberField(text: made ? madeBallsText : targetBallsText,
                               placeholder: made ? "-" : "",
                               textStyle: .headline, color: color,
                               accessibilityLabel: copy.fieldName(row, title: title),
                               identifier: made ? "setInputMade.\(setData.id)" : "setInputTotal.\(setData.id)",
                               isEditing: $isEditingScore,
                               onConfirm: confirmSetInput)
                    .background(inputCellFill, in: RoundedRectangle(cornerRadius: BTRadius.xs))
                    .overlay {
                        RoundedRectangle(cornerRadius: BTRadius.xs)
                            .stroke(made ? borderColor : .btSeparator,
                                    lineWidth: made && rowState == .active ? 1.5 : 1)
                            .allowsHitTesting(false)
                    }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func metric(_ title: String, @ViewBuilder value: () -> some View) -> some View {
        HStack(spacing: Spacing.sm) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.btTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            value().fixedSize()
        }
        .accessibilityElement(children: .combine)
    }

    /// 锁定球形的组：球形列是静态文本，会被本覆盖标签吞掉，故并入行标签
    /// （可选球形的组仍由 `BTFormationMenu` 自带「第N组球形：…」按钮元素）。
    private var rowAccessibilityLabel: String {
        var label = copy.score(setData, row: row)
        if setData.isWarmup { label += copy.localized(", 热身", ", 熱身", ", warm-up") }
        if setData.isFormationLocked,
           let mapped = formationDisplayLabel(token: setData.formationToken,
                                              name: setData.formationName,
                                              options: formationOptions, language: language) {
            label += copy.localized(", 球形：", ", 球形：", ", layout: ") + mapped
        }
        return label
    }

    private var setNumberColumn: some View {
        VStack(spacing: 0) {
            if setData.isWarmup {
                Text(copy.localized("热", "熱", "WU"))
                    .font(.btCaption2)
                    .fontWeight(.black)
                    .foregroundStyle(.white)
                    .frame(width: 24, height: 24)
                    .background(Color.btWarning)
                    .clipShape(RoundedRectangle(cornerRadius: BTRadius.xxs))
            }
            if !setData.isWarmup || language == .english {
                if language == .english || setData.mode == nil {
                    if let unit = row.unit {
                        Text(unit).font(.btCaption)
                    }
                    Text(row.number).font(.btSubheadlineMedium)
                } else {
                    Text(row.name)
                        .font(.btFootnote)
                        .fontWeight(.medium)
                }
            }
        }
        .foregroundStyle(.btTextSecondary)
        .frame(width: 32)
    }

    private var inputCellFill: Color {
        if rowState == .completed { return Color.btBGSecondary }
        return colorScheme == .dark ? Color.btBGTertiary : Color.btBGSecondary
    }

    private var madeBallsColumn: some View {
        ZStack {
            if rowState != .completed {
                RoundedRectangle(cornerRadius: 6)
                    .stroke(borderColor, lineWidth: rowState == .active ? 1.5 : 1)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(inputCellFill)
                    )
                    .frame(height: 36)
            }
            if setData.isCompleted {
                Text("\(setData.madeBalls)")
                    .font(.btHeadline)
                    .fontWeight(.bold)
                    .foregroundStyle(.btText)
            } else {
                SetNumberField(text: madeBallsText, placeholder: "-",
                               textStyle: .headline, color: .btText,
                               accessibilityLabel: copy.fieldName(row, title: copy.made),
                               isEditing: $isEditingScore,
                               onConfirm: confirmSetInput)
            }
        }
        .frame(width: 44, height: 44)
        .frame(maxWidth: .infinity)
    }

    private var targetBallsColumn: some View {
        ZStack {
            if rowState != .completed {
                RoundedRectangle(cornerRadius: 6)
                    .stroke(Color.btSeparator, lineWidth: 1)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(inputCellFill)
                    )
                    .frame(height: 36)
            }
            if setData.isCompleted {
                Text("\(setData.targetBalls)")
                    .font(.btSubheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.btTextSecondary)
            } else {
                SetNumberField(text: targetBallsText, placeholder: "",
                               textStyle: .subheadline, color: .btTextSecondary,
                               accessibilityLabel: copy.fieldName(row, title: copy.total),
                               isEditing: $isEditingScore,
                               onConfirm: confirmSetInput)
            }
        }
        .frame(width: 44, height: 44)
        .frame(maxWidth: .infinity)
    }

    private func confirmSetInput() {
        guard !setData.isCompleted, !setData.hasInvalidScore else { return }
        onComplete()
    }

    private var checkColumn: some View {
        Button(action: onComplete) {
            ZStack {
                if setData.isCompleted {
                    Circle()
                        .fill(Color.btPrimary)
                    Image(systemName: BTIcon.checkmark)
                        .font(.btCaption)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                } else {
                    Circle()
                        .stroke(Color.btSeparator, lineWidth: 1.5)
                }
            }
            .frame(width: 24, height: 24)
            .frame(width: 48, height: 48)
            .contentShape(Rectangle())
        }
        // F-AT-02: press feedback on highest-frequency complete control
        .buttonStyle(BTPressableStyle.row)
        .highPriorityGesture(TapGesture().onEnded { if !setData.hasInvalidScore { onComplete() } })
        .disabled(setData.hasInvalidScore)
        .accessibilityLabel(setData.isCompleted ? copy.localized("已完成", "已完成", "Completed")
                                                 : copy.localized("标记完成", "標記完成", "Mark complete"))
    }

    @ViewBuilder
    private var menuColumn: some View {
        if let deleteFn = onDelete {
            BTCompactMenu {
                BTCompactMenuAction(role: .destructive, action: deleteFn) {
                    Label(copy.localized("删除此组", "刪除此組", "Delete set"), systemImage: "trash")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.btFootnote14)
                    .foregroundStyle(.btTextSecondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(copy.more)
        } else {
            Image(systemName: "ellipsis")
                .font(.btFootnote14)
                .foregroundStyle(.btTextSecondary)
                .frame(width: 44, height: 44)
                .accessibilityLabel(copy.more)
        }
    }

    /// 多球形 drill：逐组选择本组打的球形（契约 §4.1 球形维度）。
    /// 计划自带组的球形是计划既定事实 → 静态文本；仅手动新增组可改选。
    /// 锁定/可选两态的球形名统一走序号制映射（token → 「球形N」）。
    private var formationDisplayText: String? {
        formationDisplayLabel(token: setData.formationToken,
                              name: setData.formationName,
                              options: formationOptions, language: language)
    }

    @ViewBuilder
    private var formationColumn: some View {
        if setData.isFormationLocked {
            // 与可选态的菜单标签同为左对齐，两态文字起点一致。
            Text(formationDisplayText ?? "-")
                .font(typeSize.isAccessibilitySize ? .caption : .btCaption)
                .fontWeight(.medium)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                .foregroundStyle(.btTextSecondary)
                .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: typeSize.isAccessibilitySize)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(minHeight: 36)
                .accessibilityLabel(copy.formationLabel(setData, name: formationDisplayText))
        } else {
            BTFormationMenu(
                options: formationOptions,
                token: $setData.formationToken,
                name: $setData.formationName,
                accessibilityText: copy.formationLabel(setData, name: formationDisplayText),
                wrapsLabel: typeSize.isAccessibilitySize
            )
        }
    }

    private var timerColumn: some View {
        Group {
            if let time = setData.completedTimeText {
                Text(time)
                    .font(typeSize.isAccessibilitySize ? .caption : .btCaption)
                    .fontWeight(.medium)
                    .foregroundStyle(.btTextSecondary)
            } else {
                Text("-")
                    .font(typeSize.isAccessibilitySize ? .caption : .btCaption)
                    .foregroundStyle(.btTextTertiary)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var successRateColumn: some View {
        Group {
            if setData.isCompleted, setData.targetBalls > 0 {
                let rate = Double(setData.madeBalls) / Double(setData.targetBalls)
                Text("\(TrainingSuccessRate.percent(made: setData.madeBalls, target: setData.targetBalls) ?? 0)%")
                    .font(typeSize.isAccessibilitySize ? .caption : .btCaption)
                    .fontWeight(.medium)
                    .foregroundStyle(Self.rateColor(rate))
            } else {
                Text("-")
                    .font(typeSize.isAccessibilitySize ? .caption : .btCaption)
                    .foregroundStyle(.btTextTertiary)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private static func rateColor(_ rate: Double) -> Color {
        if rate >= 0.9 { return .btSuccess }
        if rate >= 0.7 { return .btPrimary }
        return .btTextSecondary
    }

    private var borderColor: Color {
        switch rowState {
        case .active: return .btPrimary
        case .completed: return .btSeparator
        case .pending: return .btSeparator
        }
    }
}

// MARK: - Formation Menu

/// 球形选择菜单：训练录入表格与历史「编辑数据」共用同一组件，保证两处的视觉与
/// 写入语义一致 —— 选中一个球形即同时写 token 与**当时的显示名**（契约 §6.5）。
struct BTFormationMenu: View {
    let options: [DrillFormationOption]
    @Binding var token: String?
    @Binding var name: String?
    var accessibilityText: String
    var wrapsLabel = false
    var recordedLabel: String? = nil

    @Environment(\.cueLanguage) private var language
    private var copy: CueGridText { CueGridText(language: language) }

    /// 用户可见标签统一走序号制映射（token 优先，旧快照名回落短标签）。
    private var selectedLabel: String? {
        recordedLabel ?? formationDisplayLabel(token: token, name: name, options: options, language: language)
    }

    var body: some View {
        Menu {
            ForEach(options) { option in
                Button {
                    token = option.token
                    name = option.name
                } label: {
                    Label(option.displayLabel(in: language), systemImage: token == option.token
                        ? BTIcon.checkmarkSquare : BTIcon.square)
                }
            }
        } label: {
            HStack(spacing: 2) {
                Text(selectedLabel ?? copy.localized("选择", "選擇", "Select"))
                    .font(wrapsLabel ? .caption : .btCaption)
                    .fontWeight(.medium)
                    .lineLimit(wrapsLabel ? nil : 1)
                    .foregroundStyle(selectedLabel == nil ? .btTextTertiary : .btPrimary)
                // 已选定的组不再出下拉角标（仍可点开改选）；未选态保留引导角标。
                if selectedLabel == nil {
                    Image(systemName: BTIcon.chevronDown)
                        .font(.btMicro)
                        .foregroundStyle(.btTextTertiary)
                }
            }
            // 球形列是行内唯一的可变宽文本列，却和纯数字列平分弹性空间，分到的宽度只比
            // 标签固有宽度多 1–2 pt。SF Pro 的比例数字里「2」比「1」宽，于是同为三字的
            // 「球形1」（固有 31.3 pt）放得下、「球形2」放不下被截成「…」——同宽文本部分行
            // 截断的成因在此，与行状态无关。固定为固有宽度，让弹性数字列让出这几 pt。
            // 左对齐与锁定态静态文本起点一致（v34 后续）。
            .fixedSize(horizontal: !wrapsLabel, vertical: wrapsLabel)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(minHeight: wrapsLabel ? 44 : 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityText)
    }
}

// MARK: - RowState conformance for external use
extension BTSetInputGrid.RowState: Sendable {}

// MARK: - Preview

#Preview("BTSetInputGrid Light") {
    SetInputGridPreview()
        .background(Color.btBG)
}

#Preview("BTSetInputGrid Dark") {
    SetInputGridPreview()
        .background(Color.btBG)
        .preferredColorScheme(.dark)
}

#Preview("BTSetInputGrid Empty") {
    SetInputGridEmptyPreview()
        .background(Color.btBG)
}

private struct SetInputGridPreview: View {
    @State private var sets: [DrillSetData] = [
        DrillSetData(id: 1, madeBalls: 15, targetBalls: 15, isCompleted: true),
        DrillSetData(id: 2, madeBalls: 12, targetBalls: 15, isCompleted: true),
        DrillSetData(id: 3, madeBalls: 14, targetBalls: 15),
        DrillSetData(id: 4, targetBalls: 15),
        DrillSetData(id: 5, targetBalls: 15),
    ]

    var body: some View {
        BTSetInputGrid(
            sets: $sets,
            onAddSet: { sets.append(DrillSetData(id: sets.count + 1, targetBalls: 15)) },
            onComplete: { sets[$0].isCompleted.toggle() }
        )
        .padding(Spacing.lg)
    }
}

private struct SetInputGridEmptyPreview: View {
    @State private var sets: [DrillSetData] = []

    var body: some View {
        BTSetInputGrid(
            sets: $sets,
            onAddSet: { sets.append(DrillSetData(id: 1, targetBalls: 15)) },
            onComplete: { _ in }
        )
        .padding(Spacing.lg)
    }
}


/// Score entry uses a custom input view so Done belongs to the keypad itself.
private struct SetNumberField: UIViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let textStyle: UIFont.TextStyle
    let color: Color
    let accessibilityLabel: String
    var identifier: String? = nil
    @Binding var isEditing: Bool
    let onConfirm: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> UITextField {
        let field = UITextField()
        field.textAlignment = .center
        field.keyboardType = .numberPad
        field.returnKeyType = .done
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Coordinator.changed(_:)), for: .editingChanged)
        field.inputView = SetNumberKeyboard(field: field) { [weak field, weak coordinator = context.coordinator] in
            guard let field else { return }
            coordinator?.confirm(field)
        }
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextField, context: Context) -> CGSize? {
        if context.environment.dynamicTypeSize.isAccessibilitySize {
            let height = ceil(uiView.font?.lineHeight ?? 0) + 2 * Spacing.xs
            return CGSize(width: proposal.width ?? 44, height: max(44, height))
        }
        return CGSize(width: proposal.width ?? 44, height: proposal.height ?? 36)
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.parent = self
        if field.text != text { field.text = text }
        field.placeholder = placeholder
        let category = context.environment.dynamicTypeSize.isAccessibilitySize
            ? UIContentSizeCategory(context.environment.sizeCategory) : .large
        field.font = .preferredFont(forTextStyle: textStyle,
                                    compatibleWith: UITraitCollection(preferredContentSizeCategory: category))
        field.textColor = UIColor(color)
        field.tintColor = UIColor(Color.btPrimary)
        field.accessibilityLabel = accessibilityLabel
        field.accessibilityIdentifier = identifier
        (field.inputView as? SetNumberKeyboard)?.updateLanguage(context.environment.cueLanguage)
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: SetNumberField
        init(parent: SetNumberField) { self.parent = parent }

        func textFieldDidBeginEditing(_ textField: UITextField) { parent.isEditing = true }
        func textFieldDidEndEditing(_ textField: UITextField) { parent.isEditing = false }

        @objc func changed(_ field: UITextField) {
            parent.text = field.text ?? ""
            // Reflect the existing score binding's validation immediately.
            if field.text != parent.text { field.text = parent.text }
        }

        func textField(_ textField: UITextField, shouldChangeCharactersIn range: NSRange,
                       replacementString string: String) -> Bool {
            string.unicodeScalars.allSatisfy { $0.properties.numericType == .decimal }
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            confirm(textField)
            return true
        }

        func confirm(_ field: UITextField) {
            guard field.isFirstResponder else { return }
            field.resignFirstResponder()
            parent.onConfirm()
        }
    }
}

private final class SetNumberKeyboard: UIInputView {
    private weak var doneButton: UIButton?
    private weak var deleteButton: UIButton?

    func updateLanguage(_ language: CueLanguage) {
        let copy = CueGridText(language: language)
        doneButton?.accessibilityLabel = copy.hideKeyboard
        doneButton?.accessibilityHint = copy.confirmSetHint
        deleteButton?.accessibilityLabel = copy.deleteKey
    }

    init(field: UITextField, onConfirm: @escaping () -> Void) {
        // Four rows retain a minimum 44pt touch target; the system owns placement.
        super.init(frame: CGRect(x: 0, y: 0, width: 0, height: 260), inputViewStyle: .keyboard)
        let rows = UIStackView()
        rows.axis = .vertical
        rows.distribution = .fillEqually
        rows.spacing = Spacing.sm
        rows.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rows)
        NSLayoutConstraint.activate([
            rows.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Spacing.sm),
            rows.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -Spacing.sm),
            rows.topAnchor.constraint(equalTo: topAnchor, constant: Spacing.sm),
            rows.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor, constant: -Spacing.sm)
        ])
        for keys in [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["完成", "0", "删除"]] {
            let row = UIStackView()
            row.distribution = .fillEqually
            row.spacing = Spacing.sm
            rows.addArrangedSubview(row)
            for key in keys {
                let button = UIButton(type: .system)
                var configuration = UIButton.Configuration.filled()
                configuration.baseBackgroundColor = UIColor(Color.btBGSecondary)
                configuration.baseForegroundColor = UIColor(key == "完成" ? Color.btPrimary : Color.btText)
                configuration.cornerStyle = .medium
                if key == "完成" {
                    doneButton = button
                    configuration.image = UIImage(systemName: BTKeyboardDismissMetrics.symbolName)
                    configuration.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(
                        pointSize: BTKeyboardDismissMetrics.symbolSize, weight: .semibold)
                } else if key == "删除" {
                    deleteButton = button
                    configuration.image = UIImage(systemName: "delete.left")
                    configuration.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 22)
                } else {
                    configuration.title = key
                }
                configuration.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
                    var result = attributes
                    result.font = UIFont.preferredFont(
                        forTextStyle: key == "完成" ? .headline : .title2,
                        compatibleWith: UITraitCollection(preferredContentSizeCategory: .large))
                    return result
                }
                button.configuration = configuration
                button.accessibilityLabel = key
                button.accessibilityIdentifier = "setNumberKeyboard.\(key)"
                button.addAction(UIAction { [weak field] _ in
                    guard let field else { return }
                    switch key {
                    case "完成": onConfirm()
                    case "删除": field.deleteBackward()
                    default: field.insertText(key)
                    }
                }, for: .touchUpInside)
                row.addArrangedSubview(button)
            }
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
}
