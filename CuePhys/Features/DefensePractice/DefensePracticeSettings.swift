import SwiftUI

struct DefensePracticeSettings: View {
    @Environment(\.cueLanguage) private var language
    @State private var draft: DefenseConfiguration
    let restarting: Bool
    let recoveryIssue: PracticeRecoveryIssue?
    let onRetryRecovery: (() -> Void)?
    let onStart: (DefenseConfiguration, DefenseQuestionPreparer.Prepared) -> Void
    let onCancel: () -> Void
    @EnvironmentObject private var subscription: SubscriptionManager
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var limiter = AngleUsageLimiter.defenseTraining
    @State private var generation: Task<Void, Never>?
    @State private var preparing = false
    @State private var error: CueLanguage.Key?
    @State private var showSubscription = false
    @State private var pendingFree = false
    @StateObject private var notices = BTRuleNoticeCenter()
    init(configuration: DefenseConfiguration, restarting: Bool,
         recoveryIssue: PracticeRecoveryIssue? = nil, onRetryRecovery: (() -> Void)? = nil,
         onStart: @escaping (DefenseConfiguration, DefenseQuestionPreparer.Prepared) -> Void,
         onCancel: @escaping () -> Void) {
        let key = "defensePractice.configuration." + CurrentOwnerContext.shared.ownerKey
        var saved: DefenseConfiguration?
        if let data = UserDefaults.standard.data(forKey: key) {
            do { saved = try JSONDecoder().decode(DefenseConfiguration.self, from: data) }
            catch { PracticeRecoveryDiagnostics.record(error,stage:"defense.settingsRestore") }
        }
        _draft = State(initialValue: (restarting ? configuration : saved ?? configuration).forCurrentBank)
        _error = State(initialValue: nil)
        self.restarting = restarting; self.onStart = onStart; self.onCancel = onCancel
        self.recoveryIssue = recoveryIssue; self.onRetryRecovery = onRetryRecovery
    }
    var body: some View {
        Form {
            PracticeRecoverySection(issue: recoveryIssue, onRetry: onRetryRecovery)
            Section(language.text(.contactMode)) {
                Picker(language.text(.defenseMode), selection: $draft.mode) {
                    ForEach(DefenseMode.allCases, id: \.self) { Text(language.text($0 == .trajectory ? .defensePathMode : .defenseFreeMode)).tag($0) }
                }.pickerStyle(.segmented).accessibilityIdentifier("defense.mode")
                BTTrainingSettingsNote(language.text(draft.mode == .trajectory ? .defensePathNote : .defenseFreeNote))
            }
            Section(language.text(.defenseQuestions)) {
                BTTrainingModePicker(project: .defense, isPremium: subscription.isPremium, remainingToday: limiter.remainingToday,
                    freePractice: Binding(get: { draft.freePractice }, set: { requested in
                        if requested && !subscription.isPremium { pendingFree = true; showSubscription = true }
                        else { draft.freePractice = requested }
                    }))
            }
            Section(language.text(.historyLayoutColumn)) {
                selectionRow(language.text(.practiceAny), selected: draft.kind == nil, identifier: "defense.kind.all") { draft.kind = nil }
                ForEach(DefenseKind.allCases, id: \.self) { kind in
                    selectionRow(language.defenseKind(kind), selected: draft.kind == kind, identifier: "defense.kind." + kind.rawValue) { draft.kind = kind }
                }
            }
            Section(language.text(.practiceDemo)) { Toggle(language.text(.practicePlayStroke), isOn: $draft.playsStroke).accessibilityIdentifier("defense.playsStroke") }
            if let error { Section { BTTrainingSettingsNote(language.text(error)).foregroundStyle(.btDestructive) } }
            if preparing { ProgressView(language.text(.contactPreparing)) }
            BTTrainingSettingsResetSection {
                draft = .init(); error = nil
                notices.show(language.text(.practiceDefaultsRestored), tone: .success, priority: .mode)
            }
        }
        .disabled(preparing)
        .navigationTitle(language.text(.templateSettings)).navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden().toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .principal) { Text(language.text(.templateSettings)).font(.btHeadline).accessibilityAddTraits(.isHeader) }
            ToolbarItem(placement: .topBarLeading) {
                Button(language.text(restarting ? .layoutCancel : .back)) { generation?.cancel(); onCancel() }
                    .accessibilityIdentifier("training.settingsCancel")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(language.text(restarting ? .layoutRestart : .startTraining), action: prepare)
                    .disabled(preparing || recoveryIssue?.permitsNewPractice == false).accessibilityIdentifier("defense.start")
            }
        }
        .overlay { if let notice = notices.message { BTToastBanner(message: notice) } }
        .sheet(isPresented: $showSubscription, onDismiss: {
            if subscription.isPremium && pendingFree { draft.freePractice = true }
            pendingFree = false
        }) { SubscriptionView() }
        .onAppear { limiter.refreshDay(); if !subscription.isPremium { draft.freePractice = false } }
        .onChange(of: subscription.isPremium) { _, value in if !value { draft.freePractice = false } }
        .onChange(of: scenePhase) { _, value in
            if value != .active { generation?.cancel(); preparing = false }
            else { limiter.refreshDay() }
        }
        .onDisappear { generation?.cancel(); notices.clear() }
    }
    private func selectionRow(_ title: String, selected: Bool, identifier: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(.btText).fixedSize(horizontal: false, vertical: true)
                Spacer()
                BTSelectionIndicator(isSelected: selected)
            }.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(identifier)
        .accessibilityValue(language.text(selected ? .selected : .notSelected))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
    private func prepare() {
        guard recoveryIssue?.permitsNewPractice != false else { return }
        limiter.refreshDay()
        guard subscription.isPremium || (!draft.freePractice && !limiter.isLimitReached) else {
            showSubscription = true; return
        }
        let frozen = draft
        preparing = true; error = nil
        generation = Task { @MainActor in
            let worker = Task.detached(priority: .userInitiated) { try DefenseQuestionPreparer.prepare(frozen) }
            do {
                let prepared = try await withTaskCancellationHandler { try await worker.value } onCancel: { worker.cancel() }
                guard !Task.isCancelled else { return }
                preparing = false
                onStart(frozen, prepared)
            } catch {
                guard !Task.isCancelled else { return }
                preparing = false
                PracticeRecoveryDiagnostics.record(error, stage: "defense.prepare")
                self.error = .contactPrepareFailed
            }
        }
    }
}

extension CueLanguage {
    func defenseKind(_ kind: DefenseKind) -> String {
        switch kind {
        case .one: text(.defenseOne)
        case .two_black: text(.defenseTwoBlack)
        case .two_own: text(.defenseTwoOwn)
        case .three: text(.defenseThree)
        }
    }
}
