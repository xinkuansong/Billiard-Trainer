import SwiftUI

struct MultiBallPracticeView: View {
    let is3D: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.cueLanguage) private var language
    @State private var configuration: MultiBallConfiguration
    @State private var started = false
    @State private var restoreFailed = false
    init(is3D: Bool = false) {
        self.is3D = is3D
        _configuration = State(initialValue: .load(is3D: is3D))
    }
    var body: some View {
        Group {
            if started { FreePlayView(multiBallConfiguration: configuration, is3D: is3D) }
            else {
                ProAccessGate(requiresPremium: false) {
                    MultiBallSettingsView(configuration: configuration, isRestart: false, is3D: is3D,
                        onStart: { configuration = $0; started = true }, onCancel: { dismiss() })
                }
            }
        }
        .onAppear(perform:restore)
        .overlay {
            if restoreFailed {
                BTDecisionPanel {
                    Text(language.text(.practiceReadFailed)).accessibilityIdentifier("multiBall.restoreIssue")
                    Button(language.text(.layoutRetry), action: restore).buttonStyle(BTDecisionActionStyle(isPrimary: true))
                        .accessibilityIdentifier("multiBall.retryRestore")
                    Button(language.text(.back)) { dismiss() }.buttonStyle(BTDecisionActionStyle())
                        .accessibilityIdentifier("multiBall.exitRestore")
                }
            }
        }
    }
    private func restore() {
        do {
            if try MultiBallPracticeController.hasCheckpoint() { started = true }
            restoreFailed = false
        } catch {
            PracticeRecoveryDiagnostics.record(error,stage:"multiBall.restore")
            restoreFailed = true
        }
    }
}

struct MultiBallSettingsView: View {
    @State var configuration: MultiBallConfiguration
    @StateObject private var resetNotice = BTRuleNoticeCenter()
    @EnvironmentObject private var subscription: SubscriptionManager
    @ObservedObject private var limiter = AngleUsageLimiter.multiBallTraining
    @State private var showSubscription = false
    @State private var pendingFreePractice = false
    @State private var pendingStart = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.cueLanguage) private var language
    let isRestart: Bool
    var is3D = false
    let onStart: (MultiBallConfiguration) -> Void
    let onCancel: () -> Void
    var body: some View {
        Form {
            Section(language.text(.practiceGame)) {
                Picker(language.text(.practiceGame), selection: $configuration.game) {
                    ForEach([MultiBallConfiguration.Game.chineseEight, .rotation], id: \.self) { game in
                        Text(language.text(game == .rotation ? .profileZhuifen : .multiEightEndgame)).tag(game)
                    }
                }
                .pickerStyle(.segmented).accessibilityIdentifier("multiBall.game")
            }
            Section {
                Picker(language.text(.practiceMode), selection: $configuration.positionMode) {
                    ForEach(MultiBallConfiguration.PositionMode.allCases, id: \.self) { mode in
                        Text(language.text(mode == .planned ? .multiPlanned : .multiIndependent)).tag(mode)
                    }
                }
                .pickerStyle(.segmented).accessibilityIdentifier("multiBall.positionMode")
            } header: { Text(language.text(.practiceMode)) }
            Section(language.text(.practiceInstructions)) {
                BTTrainingSettingsNote(configuration.instructions(in: language))
                    .accessibilityIdentifier("multiBall.instructions")
            }
            Group {
                Section(language.text(.practiceVolume)) {
                    BTTrainingModePicker(project: .multiBall, isPremium: subscription.isPremium, remainingToday: limiter.remainingToday, freePractice: Binding(get: { configuration.freePractice }, set: { free in
                        if free && !subscription.isPremium { pendingFreePractice = true; showSubscription = true }
                        else { configuration.freePractice = free }
                    })).accessibilityIdentifier("multiBall.length")
                }
            }
            Section(language.text(configuration.game == .rotation ? .multiTargetCount : .multiOwnCount)) {
                ForEach(configuration.game == .rotation ? MultiBallConfiguration.rotationCounts : Array(4...8), id: \.self) { count in
                    choice(language.countText(.multiBallCount, count), selected: configuration.count == count,
                           id: "multiBall.\(configuration.game == .rotation ? "rotationCount" : "ownCount").\(count)") {
                        if configuration.game == .rotation { configuration.rotationCount = count }
                        else { configuration.ownCount = count }
                    }
                }
            }
            if configuration.game == .chineseEight {
                Section(language.text(.multiOpponents)) {
                    choice(language.countText(.multiBallCount, 0), selected: !configuration.randomOpponents, id: "multiBall.opponents.zero") { configuration.randomOpponents = false }
                    choice(language.text(.multiRandomOpponents), selected: configuration.randomOpponents, id: "multiBall.opponents.random") { configuration.randomOpponents = true }
                }
            }
            Section(language.text(.tableDisplay)) {
                Toggle(language.text(.multiPlanningMarkers), isOn: $configuration.showsPlanningMarkers)
                    .accessibilityIdentifier("multiBall.planningMarkers")
            }
            BTTrainingSettingsResetSection {
                configuration = .init()
                resetNotice.show(language.text(.practiceDefaultsRestored), tone: .success, priority: .mode)
            }
        }
        .accessibilityIdentifier("multiBall.settingsForm")
        .overlay {
            if let message = resetNotice.message {
                BTToastBanner(message: BTToastMessage(language.text(.practiceDefaultsRestored), tone: message.tone))
            }
        }
        .navigationTitle(language.text(.templateSettings))
        .navigationBarTitleDisplayMode(.inline).navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(language.text(.templateSettings)).font(.btHeadline).foregroundStyle(.btPrimary)
                    .accessibilityAddTraits(.isHeader)
            }
            ToolbarItem(placement: .topBarLeading) {
                Button(language.text(isRestart ? .layoutCancel : .back), action: onCancel).accessibilityIdentifier("multiBall.settingsCancel")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(language.text(isRestart ? .layoutRestart : .practiceStart), action: start)
                .fontWeight(.semibold).accessibilityIdentifier("multiBall.start")
            }
        }
        .onAppear { limiter.refreshDay(); if !subscription.isPremium { configuration.freePractice = false } }
        .onChange(of: subscription.isPremium) { _, premium in if !premium { configuration.freePractice = false } }
        .sheet(isPresented: $showSubscription, onDismiss: {
            if pendingFreePractice && subscription.isPremium { configuration.freePractice = true }
            if pendingStart && subscription.isPremium { start() }
            pendingFreePractice = false; pendingStart = false
        }) { SubscriptionView() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { limiter.refreshDay() } }
        .onDisappear { resetNotice.clear() }
    }
    private func start() {
        limiter.refreshDay()
        guard subscription.isPremium || (!configuration.freePractice && limiter.remainingToday > 0) else {
            pendingStart = true; showSubscription = true; return
        }
        onStart(configuration)
    }
    private func choice(_ title: String, selected: Bool, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(.btText)
                Spacer()
                BTSelectionIndicator(isSelected: selected)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
        .accessibilityValue(language.text(selected ? .selected : .notSelected))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private extension MultiBallConfiguration {
    func instructions(in language: CueLanguage) -> String {
        let opening: CueLanguage.Key = game == .rotation ? .multiRotationNote : .multiEightNote
        let play: CueLanguage.Key = positionMode == .independent
            ? .multiIndependentNote : (game == .rotation ? .multiRotationPlan : .multiEightPlan)
        #if DEBUG
        let display = language.presentationLanguage(requiring: [opening, play])
        #else
        let display = CueLanguage.simplified
        #endif
        return [display.text(opening), display.text(play)].joined(separator: display == .english ? " " : "")
    }
}
