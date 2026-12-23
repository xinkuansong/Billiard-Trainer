import SwiftUI

/// Cancel discards this form's draft; a validated batch is required before starting.
struct SceneTrainingSettings<Batch>: View {
    @Environment(\.cueLanguage) private var language
    let route: String
    let restarting: Bool
    let prepareBatch: (SceneTrainingConfiguration) throws -> Batch
    let showsSpinOptions: Bool
    private let strokePlayback: Binding<Bool>?
    private let centerReference: Binding<Bool>?
    private let twoBallMode: Binding<TwoBallMode>?
    @State private var draftMode: TwoBallMode
    @State private var draftShowsReference: Bool
    @State private var draftPlaysStroke: Bool
    @State private var modeDrafts: [TwoBallMode: TwoBallSettingsPreference] = [:]
    @State private var loadedDraft = false
    let onStart: (SceneTrainingConfiguration, Batch) -> Void
    let onCancel: () -> Void
    let recoveryIssue: PracticeRecoveryIssue?
    let onRetryRecovery: (() -> Void)?
    let onNewRecovery: (() -> Void)?
    @EnvironmentObject private var subscription: SubscriptionManager
    @Environment(\.scenePhase) private var scenePhase
    @State private var showSubscription = false
    @State private var draft: SceneTrainingConfiguration
    @State private var preparing = false
    @State private var error: CueLanguage.Key?
    @State private var generation: Task<Void, Never>?
    @State private var pendingFreePractice = false
    @State private var pendingStart = false
    @ObservedObject private var limiter: AngleUsageLimiter
    @StateObject private var resetNotice = BTRuleNoticeCenter()
    private var showsAccuracyShotSettings: Bool { route.hasPrefix("accuracy") && showsSpinOptions }
    private var usesFirstShotConditions: Bool { twoBallMode != nil || route.hasPrefix("threeBallPractice") }
    private var angleRangeDisplayOrder: [SceneTrainingConfiguration.AngleRange] {
        [.mixed] + SceneTrainingConfiguration.AngleRange.allCases.filter { $0 != .mixed }
    }
    private var showsReferenceSpin: Bool { showsSpinOptions && !showsAccuracyShotSettings && (twoBallMode == nil || draftMode == .trajectory) }
    init(route: String, configuration: SceneTrainingConfiguration, restarting: Bool,
         showsSpinOptions: Bool = false, strokePlayback: Binding<Bool>? = nil,
         centerReference: Binding<Bool>? = nil, twoBallMode: Binding<TwoBallMode>? = nil,
         recoveryIssue: PracticeRecoveryIssue? = nil, onRetryRecovery: (() -> Void)? = nil, onNewRecovery: (() -> Void)? = nil,
         prepareBatch: @escaping (SceneTrainingConfiguration) throws -> Batch,
         onStart: @escaping (SceneTrainingConfiguration, Batch) -> Void,
         onCancel: @escaping () -> Void) {
        _limiter = ObservedObject(wrappedValue: AngleUsageLimiter.training(route: route))
        self.route = route; self.restarting = restarting; self.onStart = onStart; self.onCancel = onCancel
        self.recoveryIssue = recoveryIssue; self.onRetryRecovery = onRetryRecovery; self.onNewRecovery = onNewRecovery
        self.prepareBatch = prepareBatch; self.showsSpinOptions = showsSpinOptions
        _draft = State(initialValue: configuration)
        self.centerReference = centerReference
        self.twoBallMode = twoBallMode; _draftMode = State(initialValue: twoBallMode?.wrappedValue ?? SceneTrainingSettingsDefaults.twoBallMode)
        _draftShowsReference = State(initialValue: centerReference?.wrappedValue ?? SceneTrainingSettingsDefaults.showsReference)
        self.strokePlayback = strokePlayback
        _draftPlaysStroke = State(initialValue: strokePlayback?.wrappedValue ?? SceneTrainingSettingsDefaults.playsStroke)
    }
    var body: some View {
        Form {
            PracticeRecoverySection(issue: recoveryIssue, onRetry: onRetryRecovery, onNewPractice: onNewRecovery)
            if twoBallMode != nil {
                Section(language.text(.practiceMode)) {
                    modePicker.pickerStyle(.segmented)
                }
            }
            Section(language.text(.practiceInstructions)) { explanation(practiceInstructions) }
            Section {
                BTTrainingModePicker(project: TrainingProject.from(route: route) ?? .angle, isPremium: subscription.isPremium, remainingToday: limiter.remainingToday, freePractice: Binding(get: { draft.freePractice }, set: { requested in
                    if requested && !subscription.isPremium {
                        pendingFreePractice = true; showSubscription = true
                    }
                    else { draft.freePractice = requested }
                })).accessibilityIdentifier("training.length")
            } header: {
                Text(language.text(.practiceVolume))
            } footer: {
                if route.hasPrefix("twoBallPractice") {
                    explanation(language.text(draftMode == .trajectory ? .practicePathScoring : .practicePositionScoring))
                } else if route.hasPrefix("separationPractice") {
                    explanation(language.text(.practiceSeparationScoring))
                }
            }
            if showsAccuracyShotSettings {
                Section {
                    Toggle(language.text(.practiceManualHeight), isOn: $draft.allowsManualVerticalSpin)
                        .accessibilityIdentifier("accuracy.manualVerticalSpin")
                    Toggle(language.text(.practiceManualSide), isOn: $draft.allowsManualSideSpin)
                        .accessibilityIdentifier("accuracy.manualSideSpin")
                } header: {
                    Text(language.text(.practiceShots))
                } footer: {
                    spinNote(language.text(.practiceManualHint))
                        .accessibilityIdentifier("accuracy.shotSettingsNote")
                }
            }
            if showsReferenceSpin { spinSection }
            Section(language.text(usesFirstShotConditions ? .practiceFirstAngle : .practiceAngles)) {
                ForEach(angleRangeDisplayOrder) { range in
                    Button { SceneTrainingConfiguration.toggle(range, random: .mixed, in: &draft.angleSelection) } label: {
                        HStack {
                            Text(range == .mixed ? language.text(.practiceAnyAngle) : range.displayLabel(in: language))
                                .foregroundStyle(.btText).fixedSize(horizontal: false, vertical: true)
                            Spacer()
                            BTSelectionIndicator(isSelected: draft.angleSelection.contains(range))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("training.range." + range.rawValue)
                        .accessibilityValue(language.text(draft.angleSelection.contains(range) ? .selected : .notSelected))
                        .accessibilityAddTraits(draft.angleSelection.contains(range) ? .isSelected : [])
                }
            }
            Section {
                TrainingMultiSelectRow(title: language.text(.practiceCueDistance), identifier: "training.cueDistance",
                    selection: $draft.cueDistanceSelection, choices: SceneTrainingConfiguration.Distance.allCases,
                    random: .mixed, label: { $0.settingsLabel(cue: true, language: language) },
                    summaryLabel: { $0.settingsSummary(in: language) })
                TrainingMultiSelectRow(title: language.text(.practicePocketDistance), identifier: "training.pocketDistance",
                    selection: $draft.pocketDistanceSelection, choices: SceneTrainingConfiguration.Distance.allCases,
                    random: .mixed, label: { $0.settingsLabel(cue: false, language: language) },
                    summaryLabel: { $0.settingsSummary(in: language) })
                TrainingMultiSelectRow(title: language.text(.practicePockets), identifier: "training.pockets",
                    selection: $draft.pocketSelection, choices: SceneTrainingConfiguration.Pockets.allCases,
                    random: .mixed, label: { $0.settingsLabel(in: language) })
                TrainingMultiSelectRow(title: language.text(.practiceRailDistance), identifier: "training.railDistance",
                    selection: $draft.railDistanceSelection, choices: SceneTrainingConfiguration.RailDistance.allCases,
                    random: .mixed, label: { $0.settingsLabel(in: language) })
                explanation(language.text(.practiceDistanceNote))
                    .font(.btCaption).foregroundStyle(.btTextSecondary)
                    .accessibilityIdentifier("training.conditionsInfo")
            } header: {
                Text(language.text(usesFirstShotConditions ? .practiceFirstLayout : .practiceLayout))
                    .accessibilityIdentifier("training.conditions")
            }
            if TrainingProject.from(route: route) == .aimPoint { aimErrorExplanation }
            if showsAccuracyShotSettings { spinSection }
            if strokePlayback != nil { demonstrationSection }
            if let error {
                Section {
                    explanation(language.text(error)).foregroundStyle(.btDestructive).accessibilityIdentifier("training.generationError")
                    Button(language.text(.practiceRegenerate), action: prepare)
                }
            }
            if preparing { ProgressView(language.text(.practiceChecking)) }
            BTTrainingSettingsResetSection {
                draft = .defaults(for: route)
                if twoBallMode != nil {
                    modeDrafts = Dictionary(uniqueKeysWithValues: TwoBallMode.allCases.map { ($0, .defaults(for: route)) })
                }
                draftMode = SceneTrainingSettingsDefaults.twoBallMode
                draftShowsReference = SceneTrainingSettingsDefaults.showsReference
                draftPlaysStroke = SceneTrainingSettingsDefaults.playsStroke
                error = nil
                pendingFreePractice = false; pendingStart = false
                resetNotice.show(language.text(.practiceDefaultsRestored), tone: .success, priority: .mode)
            }
        }
        .disabled(preparing)
        .overlay {
            if let message = resetNotice.message { BTToastBanner(message: message) }
        }
        .navigationTitle(language.text(.templateSettings)).navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                ViewThatFits(in: .horizontal) {
                    Text(language.text(.templateSettings)).fixedSize()
                    Text(language.text(.training))
                }
                .font(.btHeadline).foregroundStyle(.btPrimary)
                .accessibilityLabel(language.text(.templateSettings))
                .accessibilityAddTraits(.isHeader)
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(language.text(restarting ? .layoutRestart : (language == .english ? .layoutStart : .startTraining)), action: prepare)
                    .accessibilityLabel(language.text(restarting ? .layoutRestart : .startTraining))
                    .disabled(preparing || recoveryIssue?.permitsNewPractice == false).accessibilityIdentifier(route.hasPrefix("threeBallPractice") ? "threeBall.start" : route.hasPrefix("twoBallPractice") ? "twoBall.start" : (route.hasPrefix("separationPractice") || route.hasPrefix("twoBallPractice") || route.hasPrefix("threeBallPractice")) ? "separation.start" : route.hasPrefix("accuracy") ? "accuracy.start" : (route.hasPrefix("aimPoint") ? "aimPointTraining.start" : "angleTraining.start"))
            }
            ToolbarItem(placement: .topBarLeading) {
                Button(language.text(restarting ? .layoutCancel : .back)) { generation?.cancel(); onCancel() }
                    .accessibilityIdentifier("training.settingsCancel")
            }
        }
        .onAppear {
            limiter.refreshDay()
            if !loadedDraft {
                if twoBallMode != nil {
                    modeDrafts = Dictionary(uniqueKeysWithValues: TwoBallMode.allCases.map { ($0, .load(for: route, mode: $0)) })
                    if restarting { modeDrafts[draftMode] = currentModeDraft }
                    else { applyModeDraft(modeDrafts[draftMode]!) }
                } else if !restarting { draft = .load(for: route) }
                loadedDraft = true
            }
            if !subscription.isPremium { draft.freePractice = false }
        }
        .onChange(of: subscription.isPremium) { _, premium in if !premium { draft.freePractice = false } }
        .sheet(isPresented: $showSubscription, onDismiss: {
            if subscription.isPremium {
                if pendingFreePractice { draft.freePractice = true }
                if pendingStart { prepare() }
            }
            pendingFreePractice = false; pendingStart = false
        }) { SubscriptionView() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { limiter.refreshDay() }
            if phase != .active, (route.hasPrefix("separationPractice") || route.hasPrefix("twoBallPractice") || route.hasPrefix("threeBallPractice")) { generation?.cancel(); preparing = false }
        }
        .onDisappear { generation?.cancel(); resetNotice.clear() }
    }
    private var modePicker: some View {
        Picker(language.text(.practiceMode), selection: modeSelection) {
            ForEach(TwoBallMode.allCases, id: \.self) { mode in
                Text(language.text(mode == .trajectory ? .practiceMatchPath : .practicePlayPosition)).tag(mode)
            }
        }
        .accessibilityIdentifier("twoBall.mode")
    }

    private var aimErrorExplanation: some View {
        Section {
            VStack(alignment: .leading, spacing: Spacing.md) {
                Text(language.text(.practiceGrading)).font(.btSubheadlineSemibold)
                VStack(spacing: Spacing.sm) {
                    aimErrorGrade(language.text(.practicePerfect), range: "≤ 0.5 mm")
                    aimErrorGrade(language.text(.practiceVeryGood), range: language.text(.practiceVeryGoodRange))
                    aimErrorGrade(language.text(.practiceGood), range: language.text(.practiceGoodRange))
                    aimErrorGrade(language.text(.practiceFair), range: language.text(.practiceFairRange))
                    aimErrorGrade(language.text(.practicePoor), range: "> 5 mm")
                }
                explanation(language.text(.practiceGradeDirection))
                    .font(.btFootnote14).foregroundStyle(.btTextSecondary)
                Divider()
                Text(language.text(.practiceScoreRules)).font(.btSubheadlineSemibold)
                explanation(language.text(.practiceGradeMethod))
                    .font(.btCallout)
                explanation(language.text(.practiceGradeInvalid))
                    .font(.btFootnote14).foregroundStyle(.btTextSecondary)
            }
            .foregroundStyle(.btText)
            .fixedSize(horizontal: false, vertical: true)
        } header: {
            Text(language.text(.practiceAimErrors))
                .accessibilityIdentifier("aimPointTraining.errorExplanation")
        }
    }

    private func aimErrorGrade(_ grade: String, range: String) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline) {
                Text(grade).fixedSize()
                Spacer(minLength: Spacing.md)
                Text(range).monospacedDigit().fixedSize()
            }
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(grade)
                Text(range).monospacedDigit()
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(.btCallout)
        .accessibilityElement(children: .combine)
    }

    private var practiceInstructions: String {
        language.text(instructionKey)
    }

    private var instructionKey: CueLanguage.Key {
        switch TrainingProject.from(route: route) {
        case .angle:
            return .practiceAngleNote
        case .aimPoint:
            return .practiceAimNote
        case .accuracy:
            return .practiceAccuracyNote
        case .separation:
            return .practiceSeparationNote
        case .twoBall:
            return draftMode == .trajectory
                ? .practiceTwoPathNote
                : .practiceTwoPositionNote
        case .threeBall:
            return .practiceThreeNote
        default: return .practiceGenericNote
        }
    }
    private var currentModeDraft: TwoBallSettingsPreference {
        .init(configuration: draft, playsStroke: draftPlaysStroke, showsReference: draftShowsReference)
    }
    private func applyModeDraft(_ value: TwoBallSettingsPreference) {
        draft = value.configuration
        if !subscription.isPremium { draft.freePractice = false }
        draftPlaysStroke = value.playsStroke
        draftShowsReference = value.showsReference
    }
    private var modeSelection: Binding<TwoBallMode> {
        Binding(get: { draftMode }, set: { mode in
            guard mode != draftMode else { return }
            modeDrafts[draftMode] = currentModeDraft
            draftMode = mode
            applyModeDraft(modeDrafts[mode] ?? .load(for: route, mode: mode))
            error = nil
        })
    }
    private var spinSection: some View {
        Section {
            Toggle(language.text(showsAccuracyShotSettings ? .practicePresetHeight : .practiceIncludeHeight), isOn: $draft.allowsVerticalSpin)
                .accessibilityIdentifier("training.verticalSpin")
            Toggle(language.text(showsAccuracyShotSettings ? .practicePresetSide : .practiceIncludeSide), isOn: $draft.allowsSideSpin)
                .accessibilityIdentifier("training.sideSpin")
        } header: { Text(language.text(showsAccuracyShotSettings ? .practiceQuestionOptions : .practiceTargetSpin)) } footer: {
            if showsAccuracyShotSettings {
                spinNote(language.text(.practicePresetHint))
                    .accessibilityIdentifier("training.spinInfo")
            } else {
                explanation(language.text(.practiceTargetHint))
                    .accessibilityIdentifier("training.spinInfo")
            }
        }
    }
    private var demonstrationSection: some View {
        Section {
            if strokePlayback != nil {
                Toggle(language.text(.practicePlayStroke), isOn: $draftPlaysStroke)
                    .accessibilityIdentifier("separation.playsStroke")
            }
        } header: {
            Text(language.text(.practiceDemo)).accessibilityIdentifier("separation.shotSettingsHeader")
        } footer: {
            explanation(language.text(.practiceDemoHint))
                .font(.btCaption).foregroundStyle(.btTextSecondary)
                .accessibilityIdentifier("separation.aimCompensationNote")
        }
    }
    private func spinNote(_ text: String) -> some View {
        explanation(text)
            .font(.btCaption2).foregroundStyle(.btTextSecondary)
            .frame(maxWidth: .infinity, alignment: .trailing)
    }
    private func explanation(_ text: String) -> some View {
        BTTrainingSettingsNote(text)
    }
    private func prepare() {
        guard recoveryIssue?.permitsNewPractice != false else { return }
        let limiter = AngleUsageLimiter.training(route: route)
        limiter.refreshDay(); limiter.isPremium = subscription.isPremium
        guard subscription.isPremium || (!draft.freePractice && !limiter.isLimitReached) else {
            pendingStart = true
            showSubscription = true; return
        }
        preparing = true; error = nil
        let configuration = twoBallMode == nil ? draft : draft.forTwoBallMode(draftMode)
        let buildBatch = prepareBatch
        generation = Task {
            let worker = Task.detached(priority: .userInitiated) { () -> Result<Batch, Error> in
                Result { try buildBatch(configuration) }
            }
            let outcome = await withTaskCancellationHandler {
                await worker.value
            } onCancel: {
                worker.cancel()
            }
            guard !Task.isCancelled else { return }
            preparing = false
            switch outcome {
            case .success(let questions):
                if twoBallMode != nil {
                    modeDrafts[draftMode] = currentModeDraft
                    for (mode, value) in modeDrafts { value.save(for: route, mode: mode) }
                }
                configuration.save(for: route)
                twoBallMode?.wrappedValue = draftMode
                centerReference?.wrappedValue = draftShowsReference
                strokePlayback?.wrappedValue = draftPlaysStroke
                onStart(configuration, questions)
            case .failure(let failure):
                PracticeRecoveryDiagnostics.record(failure, stage: "sceneTraining.prepare")
                error = .practicePrepareFailed
            }
        }
    }
}

extension SceneTrainingSettings where Batch == [SceneTrainingQuestion] {
    init(route: String, configuration: SceneTrainingConfiguration, restarting: Bool,
         recoveryIssue: PracticeRecoveryIssue? = nil, onRetryRecovery: (() -> Void)? = nil, onNewRecovery: (() -> Void)? = nil,
         onStart: @escaping (SceneTrainingConfiguration, [SceneTrainingQuestion]) -> Void,
         onCancel: @escaping () -> Void) {
        self.init(route: route, configuration: configuration, restarting: restarting,
            recoveryIssue: recoveryIssue, onRetryRecovery: onRetryRecovery, onNewRecovery: onNewRecovery,
            prepareBatch: { configuration in
                let bank = try TrainingBankStore.load()
                return try bank.baseBatch(configuration, seed: UInt64.random(in: 0...UInt64.max), count: TrainingProject.ordinaryRoundCount).map(\.question)
            }, onStart: onStart, onCancel: onCancel)
    }
}

private extension SceneTrainingConfiguration.Distance {
    func settingsLabel(cue: Bool, language: CueLanguage) -> String {
        switch self {
        case .mixed: language.text(.practiceAny)
        case .short: language.text(cue ? .practiceCueShort : .practicePocketShort)
        case .middle: language.text(.practiceMiddleRange)
        case .long: language.text(.practiceLongRange)
        }
    }

    func settingsSummary(in language: CueLanguage) -> String {
        switch self {
        case .mixed: language.text(.practiceAny)
        case .short: language.text(.practiceShort)
        case .middle: language.text(.practiceMiddle)
        case .long: language.text(.practiceLong)
        }
    }
}

private extension SceneTrainingConfiguration.Pockets {
    func settingsLabel(in language: CueLanguage) -> String {
        switch self {
        case .mixed: language.text(.practiceAny)
        case .corner: language.text(.historyCornerPocket)
        case .side: language.text(.historySidePocket)
        }
    }
}

private extension SceneTrainingConfiguration.RailDistance {
    func settingsLabel(in language: CueLanguage) -> String {
        switch self {
        case .mixed: language.text(.practiceAny)
        case .near: language.text(.practiceNearRail)
        case .frozen: language.text(.practiceFrozenRail)
        }
    }
}

/// Native popover captures outside taps and keeps the draft when dismissed.
/// Choice buttons deliberately leave it open for repeated selection.
struct TrainingMultiSelectRow<Choice: Hashable & Identifiable>: View {
    @Environment(\.cueLanguage) private var language
    let title: String
    let identifier: String
    @Binding var selection: Set<Choice>
    let choices: [Choice]
    let random: Choice
    let label: (Choice) -> String
    var summaryLabel: ((Choice) -> String)? = nil
    @State private var expanded = false
    private var summary: String {
        let present = summaryLabel ?? label
        return choices.filter { selection.contains($0) }.map(present)
            .joined(separator: language == .english ? ", " : "、")
    }
    var body: some View {
        Button { expanded = true } label: {
            HStack(spacing: Spacing.md) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Spacing.md) {
                        Text(title).foregroundStyle(.btText).fixedSize()
                        Spacer(minLength: 0)
                        Text(summary).foregroundStyle(.btPrimary).fixedSize()
                    }
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(title).foregroundStyle(.btText)
                        Text(summary).foregroundStyle(.btPrimary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                Image(systemName: BTIcon.chevronRight).foregroundStyle(.btPrimary).accessibilityHidden(true)
            }.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier).accessibilityLabel(title).accessibilityValue(summary)
        .popover(isPresented: $expanded) {
            BTIntrinsicMenuLayout {
            VStack(spacing: 0) {
                ForEach(choices) { choice in
                    Button {
                        SceneTrainingConfiguration.toggle(choice, random: random, in: &selection)
                    } label: {
                        HStack(spacing: Spacing.md) {
                            BTSelectionIndicator(isSelected: selection.contains(choice))
                            Text(label(choice)).foregroundStyle(.btText)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }.padding(.horizontal, Spacing.lg).frame(minHeight: 44).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                        .accessibilityIdentifier(identifier + "." + String(describing: choice.id))
                        .accessibilityValue(language.text(selection.contains(choice) ? .selected : .notSelected))
                        .accessibilityAddTraits(selection.contains(choice) ? .isSelected : [])
                }
            }.padding(.vertical, Spacing.sm)
            }
            .presentationCompactAdaptation(.popover)
        }
    }
}

/// One metric contract for the live readouts and finish panel. Invalid answers
/// count in the denominator, but never contribute an invented numeric error.
struct SceneTrainingMetrics {
    let samples: [SceneTrainingSample]
    let unit: String
    var errors: [Double] { samples.compactMap(\.error).filter { $0.isFinite }.map(abs) }
    var correct: Int { errors.filter { $0 <= (unit == "mm" ? 2 : 3) }.count }
    var rate: String { Self.percentage(correct, of: samples.count) }
    var mean: String { errors.isEmpty ? "—" : String(format: "%.1f%@", errors.reduce(0,+)/Double(errors.count), unit) }
    static func percentage(_ numerator: Int, of total: Int) -> String {
        total == 0 ? "—" : String(format: "%.1f%%", Double(numerator)*100/Double(total))
    }
}

struct SceneTrainingSummary: View {
    @Environment(\.cueLanguage) private var language
    let samples: [SceneTrainingSample]
    let unit: String
    let onClose: (() -> Void)?
    var onRestart: (() -> Void)? = nil
    var body: some View {
        let metrics = SceneTrainingMetrics(samples: samples, unit: unit)
        TrainingFinishContent(metrics: [(language.text(.historyQuestionsShort), "\(samples.count)"),
                                        (language.text(.historyCorrectRate), metrics.rate),
                                        (language.text(.historyMeanShort), metrics.mean)],
                              onRestart: onRestart, onComplete: onClose)
    }
}

/// Same centered scene-decision buttons used by the table pages.
struct TrainingFinishContent: View {
    @Environment(\.cueLanguage) private var language
    let metrics: [(String, String)]
    let onRestart: (() -> Void)?
    let onComplete: (() -> Void)?
    var body: some View {
        VStack(spacing: Spacing.lg) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Spacing.xl) {
                    ForEach(metrics.indices, id: \.self) { index in
                        VStack(spacing: Spacing.xs) {
                            metricName(index)
                            metricValue(index)
                        }
                        .fixedSize()
                    }
                }
                VStack(spacing: Spacing.sm) {
                    ForEach(metrics.indices, id: \.self) { index in
                        HStack(alignment: .firstTextBaseline) {
                            metricName(index).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: Spacing.sm)
                            metricValue(index).fixedSize()
                        }
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: Spacing.md) {
                if let onRestart {
                    Button(language.text(.layoutRestart), action: onRestart).buttonStyle(BTSceneDecisionActionStyle())
                        .accessibilityIdentifier("training.restart")
                }
                if let onComplete {
                    Button(language.text(.layoutFinish), action: onComplete).buttonStyle(BTSceneDecisionActionStyle(isPrimary: true))
                        .accessibilityIdentifier("training.complete")
                }
            }
        }.padding(Spacing.lg).environment(\.colorScheme, .dark)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("training.summary")
    }

    private func metricName(_ index: Int) -> some View {
        Text(language.practiceMetricName(metrics[index].0))
            .font(.btCaption).foregroundStyle(HUDStyle.labelColor)
    }

    private func metricValue(_ index: Int) -> some View {
        Text(metrics[index].1).font(.btHeadline).monospacedDigit().foregroundStyle(.white)
    }
}

// Finish panels receive fixed captions from legacy metrics. Never interpret the value or a saved title.
private extension CueLanguage {
    func practiceMetricName(_ label: String) -> String {
        switch label {
        case "已练题数": text(.practiceAnswered)
        case "首答均分": text(.practiceFirstAnswerAverage)
        case "路线练/总": text(.practicePathsTried)
        case "跳过线/题": text(.practiceSkipped)
        case "评分题数": text(.practiceScoredCount)
        case "首杆有效率": text(.practiceValidRate)
        case "首杆均难度": text(.practiceDifficulty)
        case "有效样本": text(.practiceValidSamples)
        case "首杆均分": text(.practiceFirstShotAverage)
        case "已评分题数": text(.practiceScoredQuestions)
        case "防守均分": text(.practiceSafetyAverage)
        case "进球数量": text(.practicePocketed)
        case "进球率": text(.practicePocketRate)
        case "题数": text(.historyQuestionsShort)
        case "成功率": text(.historySuccessRate)
        default: label
        }
    }
}

// Shared by the two scene quizzes. Messages and preferences are never localized in storage.
extension CueLanguage {
    func sceneQuizGenerationMessage(_ source: String) -> String {
        switch source {
        case "暂时无法更新练习次数，请重试。": text(.multiQuotaFailed)
        case "今日题量已用完": text(.sceneQuizLimit)
        case "暂时无法准备题目，请重试。": text(.sceneQuizPrepare)
        default: source
        }
    }

    func sceneQuizAssistance(_ assisted: Bool) -> String {
        text(assisted ? .sceneQuizAssisted : .sceneQuizIndependent)
    }
}

extension SceneTrainingRun {
    func coverage(in language: CueLanguage) -> String {
        guard language != .simplified else { return coverage }
        func names(_ bands: Set<SceneTrainingConfiguration.Distance>) -> String {
            SceneTrainingConfiguration.Distance.allCases.filter { bands.contains($0) }.map { band in
                switch band {
                case .short: language.text(.practiceShort)
                case .middle: language.text(.practiceMiddle)
                case .long: language.text(.practiceLong)
                case .mixed: language.text(.practiceAny)
                }
            }.joined(separator: "/")
        }
        let distances = language.text(.sceneQuizCoverage)
            .replacingOccurrences(of: "{cue}", with: names(coveredCueBands))
            .replacingOccurrences(of: "{pocket}", with: names(coveredPocketBands))
        return reusedBankPool ? distances + " · " + language.text(.sceneQuizResampled) : distances
    }
}
