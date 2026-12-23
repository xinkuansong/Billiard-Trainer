import SwiftUI
import SwiftData

extension TrainingSession {
    /// The detail and editor must agree even if SwiftData returns a different relationship order.
    /// Tied indices (including all-zero legacy records) keep their original relative order.
    var historyEntriesInTrainingOrder: [DrillEntry] {
        drillEntries.sorted { $0.orderIndex < $1.orderIndex }
    }
}

// MARK: - Draft

/// 「编辑数据」的可编辑面：**只含这条历史记录自身的成绩数据**。
///
/// 契约 §6.5：`drillNameZh` / `criteriaText` / `unitLabel` / `passMade` / `passTotal`
/// 是写入即冻结的快照，本编辑器只读展示、不回查当前 drill 内容重建。
/// `formationToken/formationName` 例外——改它表示「这组打的其实是另一个球形」，
/// 属用户修正当时的录入错误，故选中球形时把**该球形当时的显示名**一并写入。
struct TrainingDataDraft: Equatable, Sendable {

    struct SetDraft: Identifiable, Equatable, Sendable {
        /// `DrillSet.id`
        let id: UUID
        let setNumber: Int
        /// 快照，只读，用于给输入框标单位。
        let unitLabel: String
        var madeText: String
        var targetText: String
        /// 每组用时（秒）；空串表示未记录（写回 nil）。
        var durationText: String
        var formationToken: String?
        var formationName: String?
        let recordedToken: String?
        let recordedName: String?

        // A current option is only a destination for an explicit correction.
        // Re-selecting the original token must retain this set's historical name.
        func correctionOptions(_ options: [DrillFormationOption], drillID: String? = nil,
                               language: CueLanguage = .simplified) -> [DrillFormationOption] {
            options.compactMap { option in
                guard option.token == recordedToken else { return option }
                guard let recordedName, !recordedName.isEmpty else { return nil }
                let label = CueRecordText.layout(recordedName, drillID: drillID, token: recordedToken,
                                                 language: language)
                return DrillFormationOption(token: option.token, name: recordedName,
                                            displayName: label == recordedName ? nil : label)
            }
        }
    }

    struct EntryDraft: Identifiable, Equatable, Sendable {
        /// `DrillEntry.id`
        let id: UUID
        let drillId: String
        /// 快照，只读。
        let drillNameZh: String
        /// 快照，只读。
        let criteriaText: String
        let formationOptions: [DrillFormationOption]
        var sets: [SetDraft]
    }

    var entries: [EntryDraft]

    // Compare the raw fields we overwrite, never translated labels or the ordering
    // of SwiftData relationships. A draft can outlive a sync or another editor.
    private struct OriginalScore: Equatable, Sendable {
        let entryID: UUID
        let number: Int
        let made: Int
        let target: Int
        let seconds: Int?
        let token: String?
        let name: String?
    }
    private let originalScores: [UUID: OriginalScore]

    private static func scores(in session: TrainingSession) -> [UUID: OriginalScore] {
        var scores: [UUID: OriginalScore] = [:]
        for entry in session.drillEntries {
            for set in entry.sets {
                scores[set.id] = OriginalScore(entryID: entry.id, number: set.setNumber,
                    made: set.madeBalls, target: set.targetBalls, seconds: set.durationSeconds,
                    token: set.formationToken, name: set.formationName)
            }
        }
        return scores
    }

    func matchesOriginalScores(in session: TrainingSession) -> Bool {
        originalScores == Self.scores(in: session)
    }

    // MARK: Build

    /// 多球形 drill 的可选球形；单球形（或无序列）返回空数组，不出球形列。
    /// 与录入侧 `ActiveTrainingViewModel.formationOptions(for:)` 同规则——那边是
    /// `@MainActor` 隔离的，这里的草稿构造要在非隔离上下文可用，故各自持有一份调用。
    static func formationOptions(for drillId: String) -> [DrillFormationOption] {
        let formations = DrillTryoutBoardStore.formations(for: drillId)
        guard formations.count > 1 else { return [] }
        return formations.map {
            DrillFormationOption(token: $0.token, name: $0.title, displayName: $0.displayName)
        }
    }

    init(
        session: TrainingSession,
        formationProvider: (String) -> [DrillFormationOption] = { Self.formationOptions(for: $0) }
    ) {
        originalScores = Self.scores(in: session)
        entries = session.historyEntriesInTrainingOrder.map { entry in
            EntryDraft(
                id: entry.id,
                drillId: entry.drillId,
                drillNameZh: entry.drillNameZh,
                criteriaText: entry.criteriaText,
                formationOptions: formationProvider(entry.drillId),
                sets: entry.sets
                    .sorted { $0.setNumber < $1.setNumber }
                    .map { drillSet in
                        SetDraft(
                            id: drillSet.id,
                            setNumber: drillSet.setNumber,
                            unitLabel: drillSet.unitLabel,
                            madeText: "\(drillSet.madeBalls)",
                            targetText: "\(drillSet.targetBalls)",
                            durationText: drillSet.durationSeconds.map { "\($0)" } ?? "",
                            formationToken: drillSet.formationToken,
                            formationName: drillSet.formationName,
                            recordedToken: drillSet.formationToken,
                            recordedName: drillSet.formationName
                        )
                    }
            )
        }
    }

    // MARK: Validation

    enum Field { case made, target, duration }

    /// 单组的校验信息；nil 表示合法。
    static func error(for set: SetDraft, language: CueLanguage = .simplified) -> (field: Field, message: String)? {
        guard let target = TrainingIntegerInput.parse(set.targetText.trimmingCharacters(in: .whitespaces)), target > 0 else {
            return (.target, language.text(.historyTargetInvalid))
        }
        let score = CueScoreText(language: language, includesNonBallScores: CueScoreText.isNonBall(set.unitLabel))
        let madeRaw = set.madeText.trimmingCharacters(in: .whitespaces)
        let made = madeRaw.isEmpty ? 0 : TrainingIntegerInput.parse(madeRaw)
        guard let made, made >= 0 else {
            return (.made, score.invalid)
        }
        if made > target {
            return (.made, score.tooHigh(target))
        }
        let durationRaw = set.durationText.trimmingCharacters(in: .whitespaces)
        if !durationRaw.isEmpty {
            guard let seconds = TrainingIntegerInput.parse(durationRaw), seconds >= 0 else {
                return (.duration, language.text(.historySecondsInvalid))
            }
        }
        return nil
    }

    typealias Issue = (field: Field, message: String)

    func issues(language: CueLanguage) -> [UUID: Issue] {
        var result: [UUID: Issue] = [:]
        var total = 0
        for entry in entries {
            for set in entry.sets {
                if let issue = Self.error(for: set, language: language) {
                    result[set.id] = issue
                    continue
                }
                // All counts are nonnegative and made <= target. A representable session
                // target also bounds each drill and success subtotal.
                guard let target = TrainingIntegerInput.parse(set.targetText.trimmingCharacters(in: .whitespaces)) else { continue }
                let sum = total.addingReportingOverflow(target)
                if sum.overflow {
                    result[set.id] = (.target, language.text(.historyTotalOverflow))
                } else {
                    total = sum.partialValue
                }
            }
        }
        return result
    }

    var validationErrors: [UUID: String] { issues(language: .simplified).mapValues { $0.message } }

    var isValid: Bool { validationErrors.isEmpty }

    // MARK: Apply

    enum ApplyError: LocalizedError {
        case invalidInput(count: Int)

        var errorDescription: String? {
            switch self {
            case .invalidInput(let count):
                return "有 \(count) 处数据不合法，请先修正标红的组。"
            }
        }
    }

    /// 把草稿写回模型对象。**只写成绩面**，快照字段一律不动。
    /// 调用方负责随后 `modelContext.saveTrainingChanges()`。
    func apply(to session: TrainingSession) throws {
        let errors = validationErrors
        guard errors.isEmpty else { throw ApplyError.invalidInput(count: errors.count) }
        applyValidated(to: session)
    }

    /// Used only after this immutable draft has passed validation and committed.
    func applyValidated(to session: TrainingSession) {
        precondition(isValid)
        var setsById: [UUID: DrillSet] = [:]
        for entry in session.drillEntries {
            for drillSet in entry.sets { setsById[drillSet.id] = drillSet }
        }

        for entry in entries {
            for setDraft in entry.sets {
                guard let model = setsById[setDraft.id] else { continue }
                let target = TrainingIntegerInput.parse(setDraft.targetText.trimmingCharacters(in: .whitespaces)) ?? model.targetBalls
                let madeRaw = setDraft.madeText.trimmingCharacters(in: .whitespaces)
                let made = madeRaw.isEmpty ? 0 : (TrainingIntegerInput.parse(madeRaw) ?? model.madeBalls)
                model.targetBalls = target
                model.madeBalls = made

                let durationRaw = setDraft.durationText.trimmingCharacters(in: .whitespaces)
                model.durationSeconds = durationRaw.isEmpty ? nil : TrainingIntegerInput.parse(durationRaw)

                model.formationToken = setDraft.formationToken
                model.formationName = setDraft.formationName
            }
        }
    }
}

// MARK: - Editor View

/// 历史详情页「编辑数据」：编辑这条记录自身的每组成绩、用时与球形归属。
///
/// 本轮不开放「新增/删除组」与 session 级字段（日期 / 球种 / 计划归属）。
struct TrainingDataEditorView: View {
    @Environment(\.cueLanguage) private var language
    let session: TrainingSession
    /// 保存回调。返回 nil 表示成功（编辑器自行关闭）；返回非 nil 时把该文案弹给用户，
    /// 编辑器保持打开，避免用户的修改因一次失败而丢失。
    let onSave: (TrainingDataDraft) async -> String?

    @Environment(\.dismiss) private var dismiss
    @State private var draft: TrainingDataDraft
    @State private var saveError: String?
    @State private var saving = false

    init(session: TrainingSession, onSave: @escaping (TrainingDataDraft) async -> String?) {
        self.session = session
        self.onSave = onSave
        _draft = State(initialValue: TrainingDataDraft(session: session))
    }

    var body: some View {
        let issues = draft.issues(language: language)
        let scores = CueScoreText(language: language, includesNonBallScores: draft.entries.contains {
            $0.sets.contains { CueScoreText.isNonBall($0.unitLabel) }
        })
        return NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.lg) {
                    ForEach($draft.entries) { $entry in
                        entryCard($entry, scores: scores, issues: issues)
                    }
                }
                .padding(Spacing.lg)
            }
            .disabled(saving)
            .background(Color.btBG)
            .navigationTitle(language.text(.historyEditData))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language.text(.historyCancel)) { dismiss() }
                        .accessibilityIdentifier("dataEditorCancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(language.text(.historySave)) { save() }
                        .fontWeight(.semibold)
                        .accessibilityIdentifier("dataEditorSave")
                }
            }
            .disabled(saving)
            .interactiveDismissDisabled(saving)
            .alert(language.text(.historyCannotSave), isPresented: Binding(
                get: { saveError != nil },
                set: { if !$0 { saveError = nil } }
            )) {
                Button(language.text(.acknowledge), role: .cancel) {}
            } message: {
                if let saveError { Text(saveError) }
            }
        }
    }

    // MARK: Entry card

    private func entryCard(_ entry: Binding<TrainingDataDraft.EntryDraft>, scores: CueScoreText,
                           issues: [UUID: TrainingDataDraft.Issue]) -> some View {
        let unit = scores.unitHeading(entry.wrappedValue.sets.map(\.unitLabel))
        return VStack(alignment: .leading, spacing: Spacing.md) {
            HStack(spacing: Spacing.md) {
                BTDrillListThumbnail(drillId: entry.wrappedValue.drillId)
                VStack(alignment: .leading, spacing: 2) {
                    // 快照文本：只读展示，不随当前 drill 内容变化（契约 §6.5）。
                    Text(CueRecordText.display(entry.wrappedValue.drillNameZh,
                                               id: entry.wrappedValue.drillId, language: language))
                        .font(.btHeadline)
                        .foregroundStyle(.btText)
                    if let unit {
                        Text(unit).font(.btCaption).foregroundStyle(.btTextSecondary)
                    }
                    if !entry.wrappedValue.criteriaText.isEmpty {
                        Text(CueRecordText.display(entry.wrappedValue.criteriaText,
                                                   id: entry.wrappedValue.drillId + "/criteria", language: language))
                            .font(.btCaption)
                            .foregroundStyle(.btTextSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer()
            }

            columnHeader(showFormation: !entry.wrappedValue.formationOptions.isEmpty,
                         includesNonBallScores: entry.wrappedValue.sets.contains { CueScoreText.isNonBall($0.unitLabel) })

            ForEach(entry.sets) { $set in
                if unit == nil, let rowUnit = scores.unitHeading([set.unitLabel]) {
                    Text(rowUnit).font(.btCaption).foregroundStyle(.btTextSecondary)
                }
                setEditorRow($set, drillID: entry.wrappedValue.drillId,
                             options: set.correctionOptions(entry.wrappedValue.formationOptions,
                                                            drillID: entry.wrappedValue.drillId, language: language),
                             issue: issues[set.id])
                if set.id != entry.wrappedValue.sets.last?.id {
                    Divider().foregroundStyle(.btSeparator)
                }
            }
        }
        .padding(Spacing.lg)
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
    }

    private func columnHeader(showFormation: Bool, includesNonBallScores: Bool) -> some View {
        let score = CueScoreText(language: language, includesNonBallScores: includesNonBallScores)
        return HStack(spacing: Spacing.sm) {
            Text(language.text(.historySetColumn)).frame(width: 36, alignment: .leading)
            Text(score.heading).frame(maxWidth: .infinity)
            Text(language.text(.historyTotalColumn)).frame(maxWidth: .infinity)
            Text(language.text(.historyDurationColumn)).frame(maxWidth: .infinity)
            if showFormation {
                Text(language.text(.historyLayoutColumn)).frame(maxWidth: .infinity)
            }
        }
        .font(.btCaption)
        .foregroundStyle(.btTextSecondary)
    }

    // MARK: Set row

    private func setEditorRow(
        _ set: Binding<TrainingDataDraft.SetDraft>,
        drillID: String,
        options: [DrillFormationOption],
        issue: TrainingDataDraft.Issue?
    ) -> some View {
        let number = set.wrappedValue.setNumber
        let stored = set.wrappedValue.formationName
        let current = set.wrappedValue.formationToken
        let layout = CueRecordText.layout(stored, drillID: drillID, token: current, language: language)
        let selected = options.first { $0.token == current }
        let score = CueScoreText(language: language, includesNonBallScores: CueScoreText.isNonBall(set.wrappedValue.unitLabel))
        return VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(spacing: Spacing.sm) {
                // Keep multi-digit ordinals together, separate from the scoring unit.
                Text(String(number))
                    .accessibilityLabel(language.historyNumber(.historySetNumber, number))
                    .font(.btCaption)
                    .foregroundStyle(.btTextSecondary)
                    .frame(width: 36, alignment: .leading)

                numberField(
                    text: set.madeText,
                    placeholder: "0",
                    isInvalid: issue?.field == .made,
                    identifier: "editSetMade_\(number)",
                    label: score.field(number)
                )
                numberField(
                    text: set.targetText,
                    placeholder: "1",
                    isInvalid: issue?.field == .target,
                    identifier: "editSetTarget_\(number)",
                    label: language.historyNumber(.historyTotalLabel, number)
                )
                numberField(
                    text: set.durationText,
                    placeholder: "—",
                    isInvalid: issue?.field == .duration,
                    identifier: "editSetDuration_\(number)",
                    label: language.historyNumber(.historyDurationLabel, number)
                )

                if !options.isEmpty {
                    BTFormationMenu(
                        options: options,
                        token: set.formationToken,
                        name: set.formationName,
                        accessibilityText: language.historyNumber(.historyLayoutLabel, number)
                            .replacingOccurrences(of: "{layout}", with: selected?.displayName != nil
                                ? selected?.displayLabel(in: language) ?? "" : layout ?? language.text(.historyUnselected)),
                        wrapsLabel: true,
                        recordedLabel: selected == nil && layout != stored ? layout : nil
                    )
                }
            }

            if options.isEmpty, let name = layout, !name.isEmpty {
                Text(name)
                    .font(.btCaption)
                    .foregroundStyle(.btTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("history.edit.formation.\(number)")
            }
            if let issue {
                Text(issue.message)
                    .font(.btCaption)
                    .foregroundStyle(.btDestructive)
                    .accessibilityIdentifier("editSetError_\(number)")
            }
        }
    }

    private func numberField(
        text: Binding<String>,
        placeholder: String,
        isInvalid: Bool,
        identifier: String,
        label: String
    ) -> some View {
        TextField(placeholder, text: text)
            .keyboardType(.numberPad)
            .multilineTextAlignment(.center)
            .font(.btSubheadline)
            .foregroundStyle(.btText)
            .frame(minHeight: 44)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color.btBGTertiary.opacity(0.4))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .stroke(isInvalid ? Color.btDestructive : Color.btSeparator,
                            lineWidth: isInvalid ? 1.5 : 1)
            )
            .accessibilityIdentifier(identifier)
            .accessibilityLabel(label)
    }

    // MARK: Save

    private func save() {
        let errors = draft.validationErrors
        guard errors.isEmpty else {
            saveError = language.historyNumber(errors.count == 1 ? .historyOneInvalid : .historyManyInvalid, errors.count)
            return
        }
        guard !saving else { return }
        saving = true
        let snapshot = draft
        Task { @MainActor in
            defer { saving = false }
            if let message = await onSave(snapshot) { saveError = message }
            else { dismiss() }
        }
    }
}
