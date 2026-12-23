import SwiftUI

struct KickPracticeSettings: View {
    @Environment(\.cueLanguage) private var language
    @State private var draft: KickConfiguration
    let restarting: Bool
    let recoveryIssue: PracticeRecoveryIssue?
    let onRetryRecovery: (() -> Void)?
    let onStart: (KickConfiguration, KickQuestionPreparer.Prepared) -> Void
    let onCancel: () -> Void
    @EnvironmentObject private var subscription: SubscriptionManager
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var limiter = AngleUsageLimiter.kickTraining
    @State private var generation: Task<Void, Never>?
    @State private var preparing = false
    @State private var error: CueLanguage.Key?
    @State private var showSubscription = false
    @State private var pendingFree = false
    @StateObject private var notices = BTRuleNoticeCenter()
    init(configuration: KickConfiguration, restarting: Bool,
         recoveryIssue: PracticeRecoveryIssue? = nil, onRetryRecovery: (() -> Void)? = nil,
         onStart: @escaping (KickConfiguration, KickQuestionPreparer.Prepared) -> Void,
         onCancel: @escaping () -> Void) {
        let saved = UserDefaults.standard.data(forKey: "kickPractice.configuration")
            .flatMap { try? JSONDecoder().decode(KickConfiguration.self, from: $0) }
        _draft = State(initialValue: restarting ? configuration : saved ?? configuration)
        self.restarting = restarting; self.onStart = onStart; self.onCancel = onCancel
        self.recoveryIssue = recoveryIssue; self.onRetryRecovery = onRetryRecovery
    }
    var body: some View {
        Form {
            PracticeRecoverySection(issue: recoveryIssue, onRetry: onRetryRecovery)
            Section(language.text(.practiceInstructions)) {
                BTTrainingSettingsNote(language.text(.kickInstructions))
            }
            Section(language.text(.contactMode)) {
                BTTrainingModePicker(project: .kick, isPremium: subscription.isPremium, remainingToday: limiter.remainingToday,
                    freePractice: Binding(get: { draft.freePractice }, set: { requested in
                        if requested && !subscription.isPremium { pendingFree = true; showSubscription = true }
                        else { draft.freePractice = requested }
                    }))
            }
            Section {
                ForEach(0...4, id: \.self) { count in
                    Button { draft.railCount = count == 0 ? nil : count } label: {
                        HStack {
                            Text(count == 0 ? language.text(.practiceAny) : language.railCountLabel(count)).foregroundStyle(.btText)
                            Spacer()
                            BTSelectionIndicator(isSelected: draft.railCount == (count == 0 ? nil : count))
                        }
                    }.buttonStyle(.plain)
                        .accessibilityIdentifier("kick.railCount.\(count)")
                        .accessibilityValue(draft.railCount == (count == 0 ? nil : count) ? language.text(.selected) : language.text(.notSelected))
                }
            } header: { Text(language.text(.railPracticeCount)) } footer: {
                BTTrainingSettingsNote(language.text(.railPracticeHint))
            }
            Section(language.text(.contactHints)) {
                Toggle(language.text(.contactColors), isOn: $draft.showsRailColors)
                    .accessibilityIdentifier("kick.railColors")
            }
            Section(language.text(.practicePlayStroke)) { Toggle(language.text(.contactPlayback), isOn: $draft.playsStroke).accessibilityIdentifier("kick.playsStroke") }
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
                    .disabled(preparing || recoveryIssue?.permitsNewPractice == false).accessibilityIdentifier("kick.start")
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
    private func prepare() {
        guard recoveryIssue?.permitsNewPractice != false else { return }
        limiter.refreshDay()
        guard subscription.isPremium || (!draft.freePractice && !limiter.isLimitReached) else {
            showSubscription = true; return
        }
        let frozen = draft
        preparing = true; error = nil
        generation = Task { @MainActor in
            let worker = Task.detached(priority: .userInitiated) { try KickQuestionPreparer.prepare(frozen) }
            do {
                let prepared = try await withTaskCancellationHandler { try await worker.value } onCancel: { worker.cancel() }
                guard !Task.isCancelled else { return }
                preparing = false
                if let data = try? JSONEncoder().encode(frozen) { UserDefaults.standard.set(data, forKey: "kickPractice.configuration") }
                onStart(frozen, prepared)
            } catch {
                guard !Task.isCancelled else { return }
                preparing = false
                PracticeRecoveryDiagnostics.record(error, stage: "kick.prepare")
                self.error = .contactPrepareFailed
            }
        }
    }
}
