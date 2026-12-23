import SwiftUI

struct SpatialQuizSettings: View {
    @Environment(\.cueLanguage) private var language
    @ObservedObject var vm: SpatialQuizViewModel
    @ObservedObject private var limiter: AngleUsageLimiter
    @State private var draft: SpatialQuizConfiguration
    @EnvironmentObject private var subscription: SubscriptionManager
    @StateObject private var notices = BTRuleNoticeCenter()
    @State private var pendingFree = false
    let onCancel: ()->Void
    init(vm: SpatialQuizViewModel,onCancel:@escaping ()->Void) {
        self.vm=vm;self.onCancel=onCancel;self.limiter=vm.limiter
        let saved=vm.savedConfiguration
        _draft=State(initialValue:vm.record?.configuration ?? saved ?? .init())
    }
    var body: some View {
        Form {
            PracticeRecoverySection(issue:vm.recoveryIssue,onRetry:vm.retryRecovery)
            Section(language.text(.practiceVolume)) {
                BTTrainingModePicker(project: vm.mode == .masse ? .masse : .jump, isPremium:subscription.isPremium, remainingToday:limiter.remainingToday,
                    freePractice:Binding(get:{draft.freePractice},set:{value in
                        if value && !subscription.isPremium { pendingFree=true;vm.needsSubscription=true }
                        else { draft.freePractice=value }
                    }))
            }
            Section(language.text(.practiceInstructions)) {
                BTTrainingSettingsNote(language.text(vm.mode == .masse ? .spatialMasseGuide : .spatialJumpGuide))
            }
            if let manifest=vm.bank?.manifest {
                Section(language.text(.spatialDistance)) {
                    choice(language.text(.practiceAny),selected:draft.filter.distanceBin == nil) { draft.filter.distanceBin=nil }
                    ForEach(manifest.distanceBins,id:\.self) { bin in
                        choice(language.spatialDistanceRange(bin),selected:draft.filter.distanceBin == bin) { draft.filter.distanceBin=bin }
                    }
                }
                Section {
                    choice(language.text(.practiceAny),selected:draft.filter.s == nil) { draft.filter.s=nil }
                    ForEach(manifest.sValues,id:\.self) { value in
                        choice(language.spatialPositionValue(value),selected:draft.filter.s == value) { draft.filter.s=value }
                    }
                } header: { Text(language.text(.spatialPosition)) } footer: { BTTrainingSettingsNote(language.text(.spatialPositionHint)) }
                Section {
                    choice(language.text(.practiceAny),selected:draft.filter.q == nil) { draft.filter.q=nil }
                    ForEach(manifest.qValues,id:\.self) { value in
                        choice(language.spatialBlockageValue(value),selected:draft.filter.q == value) { draft.filter.q=value }
                    }
                } header: { Text(language.text(.spatialBlockage)) } footer: { BTTrainingSettingsNote(language.text(.spatialBlockageHint)) }
            }
            BTTrainingSettingsResetSection {
                draft = .init();notices.show(language.text(.practiceDefaultsRestored),tone:.success,priority:.mode)
            }
        }
        .navigationTitle(language.text(.templateSettings)).navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden().toolbar(.hidden,for:.tabBar)
        .toolbar {
            ToolbarItem(placement:.principal) {
                ViewThatFits(in: .horizontal) {
                    Text(language.text(.templateSettings)).fixedSize()
                    Text(language.text(.training))
                }
                .font(.btHeadline).accessibilityLabel(language.text(.templateSettings))
                .accessibilityAddTraits(.isHeader)
            }
            ToolbarItem(placement:.topBarLeading) { Button(language.text(vm.record == nil ? .back : .layoutCancel),action:onCancel).accessibilityIdentifier("training.settingsCancel") }
            ToolbarItem(placement:.topBarTrailing) {
                Button(language.text(vm.record == nil ? (language == .english ? .layoutStart : .startTraining) : .layoutRestart)) { vm.start(draft) }
                    .disabled(vm.bank == nil || vm.recoveryIssue?.permitsNewPractice == false).accessibilityIdentifier(vm.identifier+".start")
            }
        }
        .overlay { if let notice=notices.message { BTToastBanner(message:notice) } }
        .onChange(of:subscription.isPremium) { _,value in
            if value && pendingFree { draft.freePractice=true;pendingFree=false }
            else if !value { draft.freePractice=false }
        }
        .onAppear { limiter.refreshDay(); if !subscription.isPremium { draft.freePractice = false } }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in limiter.refreshDay() }
        .onDisappear { notices.clear() }
    }
    private func choice(_ title:String,selected:Bool,action:@escaping ()->Void)->some View {
        Button(action:action) {
            HStack { Text(title).foregroundStyle(.btText).fixedSize(horizontal:false,vertical:true);Spacer();BTSelectionIndicator(isSelected:selected) }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityValue(language.text(selected ? .selected : .notSelected))
    }
}

private extension CueLanguage {
    func spatialDistanceRange(_ bin: Int) -> String {
        text(.spatialMeters)
            .replacingOccurrences(of: "{low}", with: String(format:"%.1f", Double(bin) / 2))
            .replacingOccurrences(of: "{high}", with: String(format:"%.1f", Double(bin+1) / 2))
    }

    func spatialPositionValue(_ value: Double) -> String {
        text(.spatialPositionValue).replacingOccurrences(of: "{value}", with: String(format:"%.0f", value * 100))
    }

    func spatialBlockageValue(_ value: Double) -> String {
        text(.spatialBlockageValue).replacingOccurrences(of: "{value}", with: String(format:"%.2f", value))
    }
}
