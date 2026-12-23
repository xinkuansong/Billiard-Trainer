import SwiftUI
import SwiftData

struct ManualTrainingView: View {
    let ownerKey: String
    var existing: TrainingSession? = nil
    var presentsAsSheet = false
    var onSaved: (() -> Void)? = nil
    @Environment(\.cueLanguage) private var language
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FocusState private var noteFocused: Bool
    @State private var recordID = UUID()
    @State private var date = Date()
    @State private var lastSelectableDate = Self.dayLimit(now: Date(), calendar: .current)
    @State private var minutes = ""
    @State private var ballType = "chinese8"
    @State private var content = ""
    @State private var note = ""
    @State private var error: CueLanguage.Key?
    @State private var saving = false
    @State private var confirmOldDate = false
    @EnvironmentObject private var subscription: SubscriptionManager

    // Manual records use local noon. A moving maximum of Date() would put
    // today's saved selection outside the picker range every morning.
    static func dayLimit(now: Date, calendar: Calendar) -> Date {
        guard let day = calendar.dateInterval(of: .day, for: now) else { return now }
        return day.end.addingTimeInterval(-1)
    }

    var body: some View {
        ScrollViewReader { proxy in
        Form {
            Section {
                DatePicker(language.text(.manualDate), selection: $date, in: ...lastSelectableDate, displayedComponents: .date)
                    .environment(\.locale, language.historyLocale)
                    .accessibilityIdentifier("manualTraining.date")
                HStack {
                    Text(language.text(.manualDuration))
                    TextField(language.text(.manualDuration), text: $minutes, prompt: Text(verbatim: ""))
                        .keyboardType(.numberPad).multilineTextAlignment(.trailing)
                        .accessibilityLabel(language.text(.manualDuration))
                        .accessibilityIdentifier("manualTraining.minutes")
                    Text(language.text(.summaryMinute)).foregroundStyle(.btTextAnnotation)
                }
                Picker(language.text(.libraryGame), selection: $ballType) {
                    Text(language.text(.historyChineseEight)).tag("chinese8")
                    Text(language.text(.historyNineBall)).tag("nineBall")
                    Text(language.text(.historySnooker)).tag("snooker")
                }
                .accessibilityIdentifier("manualTraining.game")
            }
            Section {
                TextField(language.text(.manualContentExample), text: $content, axis: .vertical)
                    .lineLimit(2...4).accessibilityIdentifier("manualTraining.content")
            } header: {
                Text(language.text(.manualContentTitle))
            } footer: {
                Text(language.text(.manualContentHint)).fixedSize(horizontal: false, vertical: true)
            }
            Section(language.text(.manualNotesOptional)) {
                TextField(language.text(.manualNotesPrompt), text: $note, axis: .vertical)
                    .lineLimit(4...10).focused($noteFocused).id("manualTraining.note")
                    .accessibilityIdentifier("manualTraining.note")
            }
            Section {
                Text(language.text(.manualEffect))
                    .font(.btFootnote).foregroundStyle(.btTextAnnotation)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(.btBody).tint(.btPrimary)
        .scrollDismissesKeyboard(.interactively)
        .onChange(of: noteFocused) { _, focused in
            if focused { withAnimation(BTMotion.easeInOutFast) { proxy.scrollTo("manualTraining.note", anchor: .center) } }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
            if noteFocused { withAnimation(BTMotion.easeInOutFast) { proxy.scrollTo("manualTraining.note", anchor: .center) } }
        }
        }
        .navigationTitle(language.text(existing == nil ? .historyManual : .historyEditManual))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button {
                    noteFocused = false
                    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                } label: { Image(systemName: BTKeyboardDismissMetrics.symbolName) }
                .accessibilityLabel(language.text(.summaryHideKeyboard)).accessibilityIdentifier("manualTraining.dismissKeyboard")
            }
            if presentsAsSheet {
                ToolbarItem(placement: .cancellationAction) { Button(language.text(.summaryCancel)) { dismiss() } }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(language.text(.summarySave)) {
                    if !subscription.isPremium && date < HistoryAccessController.cutoffDate() { confirmOldDate = true }
                    else { save() }
                }.disabled(saving || content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || TrainingIntegerInput.parse(minutes) == nil)
                    .accessibilityIdentifier("manualTraining.save")
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            lastSelectableDate = Self.dayLimit(now: Date(), calendar: .current)
        }
        .onAppear {
            lastSelectableDate = Self.dayLimit(now: Date(), calendar: .current)
            if let existing {
                date = existing.reportingDate; minutes = String(existing.totalDurationMinutes)
                ballType = existing.ballType; content = existing.sourceTitleSnapshot ?? ""; note = existing.note
            }
        }
        .confirmationDialog(language.text(.manualOldDate), isPresented: $confirmOldDate, titleVisibility: .visible) {
            Button(language.text(.manualSaveAnyway)) { save() }
            Button(language.text(.summaryCancel), role: .cancel) {}
        } message: { Text(language.text(.manualOldDateMessage)) }
        .alert(language.text(.summaryNotSaved), isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button(language.text(.summaryDismiss), role: .cancel) {}
        } message: { if let error { Text(language.text(error)) } }
    }

    private func save() {
        guard !saving, let savedMinutes = TrainingIntegerInput.parse(minutes) else { return }
        saving = true
        let savedDate = date, savedBallType = ballType
        let savedContent = content, savedNote = note
        Task { @MainActor in
            defer { saving = false }
            do {
                try await TrainingUtilityStore.saveManual(context: context, ownerKey: ownerKey, existing: existing,
                    date: savedDate, minutes: savedMinutes, ballType: savedBallType, content: savedContent,
                    note: savedNote, isPremium: subscription.isPremium, recordID: recordID)
                onSaved?(); dismiss()
            } catch is CancellationError { }
            catch { self.error = Self.messageKey(for: error) }
        }
    }

    private static func messageKey(for error: Error) -> CueLanguage.Key {
        switch error as? TrainingUtilityStore.Failure {
        case .invalid: .manualInvalid
        case .ownerChanged: .manualOwnerChanged
        case .historyLocked: .summaryLocked
        case .recordUnavailable: .manualUnavailable
        case nil: .summarySaveRetry
        }
    }
}

#Preview("Light") {
    NavigationStack { ManualTrainingView(ownerKey: DeviceGuestIdentity.ownerKey()) }
        .modelContainer(ModelContainerFactory.makeInMemoryContainer()).environmentObject(SubscriptionManager.shared)
}
#Preview("Dark") {
    NavigationStack { ManualTrainingView(ownerKey: DeviceGuestIdentity.ownerKey()) }
        .modelContainer(ModelContainerFactory.makeInMemoryContainer()).environmentObject(SubscriptionManager.shared)
        .preferredColorScheme(.dark)
}
