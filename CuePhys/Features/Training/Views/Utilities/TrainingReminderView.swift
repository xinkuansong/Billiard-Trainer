import SwiftUI

struct TrainingReminderView: View {
    @ObservedObject private var prefs = UserPreferences.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @State private var enabled = UserPreferences.shared.reminderEnabled
    @State private var time = UserPreferences.shared.localReminderTime
    @State private var weekdays = UserPreferences.shared.reminderWeekdays
    @State private var authorization: TrainingReminderAuthorization = .notDetermined
    @State private var saving = false
    @State private var error: TrainingReminderScheduler.EnableResult?
    @Environment(\.cueLanguage) private var language
    private var days: [(Int, String)] { language.reminderDays }


    var body: some View {
        Form {
            Section {
                Toggle(language.text(.goalReminderToggle), isOn: $enabled).accessibilityIdentifier("trainingReminder.enabled")
                if enabled {
                    DatePicker(language.text(.goalReminderTime), selection: $time, displayedComponents: .hourAndMinute)
                        .environment(\.locale, language.historyLocale)
                }
            } footer: { Text(language.text(.goalReminderDevice)) }
            if enabled {
                Section(language.text(.goalReminderRepeat)) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: Spacing.xs) { weekdayButtons }.fixedSize(horizontal: true, vertical: false)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 56))], spacing: Spacing.sm) { weekdayButtons }
                    }.padding(.vertical, Spacing.xs)

                }
            }
            if enabled, !weekdays.isEmpty {
                Section {
                    Text(language.reminderSummary(weekdays))
                        .accessibilityIdentifier("trainingReminder.days")
                    if let nextDate {
                        Text(language.reminderNext(nextDate))
                            .accessibilityIdentifier("trainingReminder.next")
                            .font(.btFootnote).foregroundStyle(.btTextAnnotation)
                    }
                }
            }
            Section {
                if authorization == .denied {
                    Text(language.text(.goalNotificationsDenied)).foregroundStyle(.btTextAnnotation)
                        .accessibilityIdentifier("trainingReminder.authorization")
                    Button(language.text(.goalNotificationsOpen)) {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                } else {
                    Text(authorization == .allowed ? language.text(.goalNotificationsAllowed) : language.text(.goalNotificationsPrompt))
                        .accessibilityIdentifier("trainingReminder.authorization")
                        .font(.btFootnote).foregroundStyle(.btTextAnnotation)
                }
            }
        }.font(.btBody).tint(.btPrimary)
        .navigationTitle(language.text(.homeReminder)).navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .navigationBarBackButtonHidden(saving)
        .interactiveDismissDisabled(saving)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(language.text(.layoutSave)) { Task { await save() } }.disabled(saving || (enabled && weekdays.isEmpty))
            }
        }
        .task { authorization = await TrainingReminderScheduler.shared.authorization() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { authorization = await TrainingReminderScheduler.shared.authorization() } }
        }
        .alert(language.text(.goalReminderAlert), isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button(language.text(.summaryDismiss), role: .cancel) {}
        } message: { Text(error?.message(in: language) ?? "") }
    }

    private var weekdayButtons: some View {
        ForEach(days, id: \.0) { day in
            Button {
                if weekdays.contains(day.0) { weekdays.remove(day.0) } else { weekdays.insert(day.0) }
            } label: {
                Text(day.1).font(.btSubheadlineMedium)
                    .foregroundStyle(weekdays.contains(day.0) ? Color.btPrimary : .btTextAnnotation)
                    .frame(minWidth: 44, minHeight: 44)
                    .background(weekdays.contains(day.0) ? Color.btPrimaryMuted : .btBG)
                    .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
            }.buttonStyle(.plain)
                .accessibilityIdentifier("trainingReminder.weekday." + String(day.0))
                .accessibilityAddTraits(weekdays.contains(day.0) ? .isSelected : [])
                .accessibilityValue(weekdays.contains(day.0) ? language.text(.planDetailSelected) : language.text(.planDetailUnselected))
        }
    }

    private var nextDate: Date? {
        let components = Calendar.current.dateComponents([.hour, .minute], from: time)
        return weekdays.compactMap { weekday in
            Calendar.current.nextDate(after: Date(), matching: DateComponents(hour: components.hour, minute: components.minute, weekday: weekday), matchingPolicy: .nextTime)
        }.min()
    }

    private func save() async {
        saving = true
        defer { saving = false }
        if !enabled {
            TrainingReminderScheduler.shared.disable()
            prefs.persistReminder(enabled: false)
            dismiss()
            return
        }
        let result = await TrainingReminderScheduler.shared.enable(at: time, weekdays: weekdays)
        switch result {
        case .scheduled:
            prefs.reminderWeekdays = weekdays
            prefs.persistReminder(enabled: true, time: time)
            dismiss()
        case .permissionDenied:
            enabled = false
            authorization = .denied
            TrainingReminderScheduler.shared.disable()
            prefs.persistReminder(enabled: false)
            error = result
        case .failed:
            error = result
        }
    }
}

#Preview("Light") { NavigationStack { TrainingReminderView() } }
#Preview("Dark") { NavigationStack { TrainingReminderView() }.preferredColorScheme(.dark) }

extension CueLanguage {
    // Calendar weekday numbers stay Sunday = 1 ... Saturday = 7.
    // The reminder editor and its preview always start on Monday.
    var reminderDays: [(Int, String)] {
        let template = text(.homeWeekday)
        return zip([2, 3, 4, 5, 6, 7, 1], homeWeekdays).map { number, abbreviation in
            (number, template.replacingOccurrences(of: "{day}", with: abbreviation))
        }
    }

    func reminderSummary(_ selected: Set<Int>) -> String {
        reminderDays.filter { selected.contains($0.0) }.map(\.1)
            .joined(separator: self == .english ? ", " : "、")
    }

    func reminderNext(_ date: Date) -> String {
        let format = Date.FormatStyle(date: .abbreviated, time: .shortened, locale: historyLocale)
        return text(.goalReminderNext).replacingOccurrences(of: "{date}", with: date.formatted(format))
    }
}
