import SwiftUI

struct BankPracticeSettings: View {
    @Environment(\.cueLanguage) private var language
    @State private var draft: BankConfiguration
    private let preferenceKey: String
    let restarting: Bool
    let recoveryIssue: PracticeRecoveryIssue?
    let onRetryRecovery: (() -> Void)?
    let onStart: (BankConfiguration, BankQuestionPreparer.Prepared) -> Void
    let onCancel: () -> Void
    @EnvironmentObject private var subscription: SubscriptionManager
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var limiter = AngleUsageLimiter.bankTraining
    @State private var generation: Task<Void, Never>?
    @State private var preparing = false
    @State private var error: CueLanguage.Key?
    @State private var showSubscription = false
    @State private var pendingFree = false
    @StateObject private var notices = BTRuleNoticeCenter()
    init(configuration: BankConfiguration, restarting: Bool,
         recoveryIssue: PracticeRecoveryIssue? = nil, onRetryRecovery: (() -> Void)? = nil,
         onStart: @escaping (BankConfiguration, BankQuestionPreparer.Prepared) -> Void,
         onCancel: @escaping () -> Void) {
        let key = "bankPractice.configuration." + CurrentOwnerContext.shared.ownerKey
        preferenceKey = key
        var saved: BankConfiguration?
        if let data = UserDefaults.standard.data(forKey: key) {
            do { saved = try JSONDecoder().decode(BankConfiguration.self, from: data) }
            catch { PracticeRecoveryDiagnostics.record(error,stage:"bank.settingsRestore") }
        }
        _draft = State(initialValue: (restarting ? configuration : saved ?? configuration).forCurrentBank)
        _error = State(initialValue: nil)
        self.restarting = restarting; self.onStart = onStart; self.onCancel = onCancel
        self.recoveryIssue = recoveryIssue; self.onRetryRecovery = onRetryRecovery
    }
    var body: some View {
        Form {
            PracticeRecoverySection(issue: recoveryIssue, onRetry: onRetryRecovery)
            Section(language.text(.practiceMode)) {
                BTTrainingModePicker(project: .bank, isPremium: subscription.isPremium, remainingToday: limiter.remainingToday,
                    freePractice: Binding(get: { draft.freePractice }, set: { requested in
                        if requested && !subscription.isPremium { pendingFree = true; showSubscription = true }
                        else { draft.freePractice = requested }
                    }))
            }
            Section(language.text(.practiceInstructions)) {
                BTTrainingSettingsNote(language.text(.bankInstructions))
            }
            Section {
                pocketChoice(nil, title: language.text(.practiceAny))
                ForEach(BankPocketType.allCases, id: \.self) { pocketChoice($0, title: language.text($0 == .middle ? .historySidePocket : .bankCorner)) }
            } header: { Text(language.text(.railPracticePocket)) } footer: { BTTrainingSettingsNote(language.text(.bankPocketHint)) }
            Section {
                ForEach([0] + Array(BankConfiguration.availableRailCounts), id: \.self) { count in
                    Button { draft.railCount = count == 0 ? nil : count } label: {
                        HStack {
                            Text(count == 0 ? language.text(.practiceAny) : language.railCountLabel(count)).foregroundStyle(.btText)
                            Spacer()
                            BTSelectionIndicator(isSelected: draft.railCount == (count == 0 ? nil : count))
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                        .accessibilityIdentifier("bank.railCount.\(count)")
                        .accessibilityValue(draft.railCount == (count == 0 ? nil : count) ? language.text(.selected) : language.text(.notSelected))
                }
            } header: { Text(language.text(.railPracticeCount)) } footer: {
                BTTrainingSettingsNote(language.text(.railPracticeHint))
            }
            Section(language.text(.tableDisplay)) {
                Toggle(language.text(.contactColors), isOn: $draft.showsRailColors)
                    .accessibilityIdentifier("bank.railColors")
            }
            Section(language.text(.practiceDemo)) { Toggle(language.text(.practicePlayStroke), isOn: $draft.playsStroke).accessibilityIdentifier("bank.playsStroke") }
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
                Button(restarting ? language.text(.layoutCancel) : language.text(.layoutBack)) { generation?.cancel(); onCancel() }
                    .accessibilityIdentifier("training.settingsCancel")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(restarting ? language.text(.layoutRestart) : language.text(.startTraining), action: prepare)
                    .disabled(preparing || recoveryIssue?.permitsNewPractice == false).accessibilityIdentifier("bank.start")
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
    private func pocketChoice(_ value: BankPocketType?, title: String) -> some View {
        Button { draft.pocketType = value } label: {
            HStack {
                Text(title).foregroundStyle(.btText)
                Spacer()
                BTSelectionIndicator(isSelected: draft.pocketType == value)
            }.contentShape(Rectangle())
        }.buttonStyle(.plain)
            .accessibilityIdentifier("bank.pocket.\(value?.rawValue ?? "all")")
            .accessibilityValue(draft.pocketType == value ? language.text(.selected) : language.text(.notSelected))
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
            let worker = Task.detached(priority: .userInitiated) { try BankQuestionPreparer.prepare(frozen) }
            do {
                let prepared = try await withTaskCancellationHandler { try await worker.value } onCancel: { worker.cancel() }
                guard !Task.isCancelled else { return }
                preparing = false
                let data = try JSONEncoder().encode(frozen)
                UserDefaults.standard.set(data, forKey: preferenceKey)
                onStart(frozen, prepared)
            } catch {
                guard !Task.isCancelled else { return }
                preparing = false
                PracticeRecoveryDiagnostics.record(error, stage: "bank.prepare")
                self.error = .contactPrepareFailed
            }
        }
    }
}
