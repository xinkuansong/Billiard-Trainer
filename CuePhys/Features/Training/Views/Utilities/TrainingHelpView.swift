import SwiftUI

struct TrainingHelpView: View {
    @Environment(\.cueLanguage) private var language
    @EnvironmentObject private var authState: AuthState
    let ownerKey: String
    var body: some View {
        List {
            Section(language.text(.startTraining)) {
                DisclosureGroup {
                    Text(language.text(.helpScheduleAnswer))
                    // The editor pushes a TrainingRoute. Keep its parent on the same path
                    // so Back returns to the list, then to this expanded question.
                    NavigationLink(language.text(.helpBrowsePlans), value: TrainingRoute.planList)
                } label: {
                    questionLabel(language.text(.helpSchedule), systemImage: BTIcon.calendar)
                }
                DisclosureGroup {
                    Text(language.text(.helpManualAnswer))
                    NavigationLink(language.text(.historyManual)) { ManualTrainingView(ownerKey: ownerKey) }
                } label: {
                    questionLabel(language.text(.helpManual), systemImage: BTIcon.editPad)
                }
            }
            Section(language.text(.helpReviewSection)) {
                DisclosureGroup {
                    Text(language.text(.helpNotesAnswer))
                    NavigationLink(language.text(.helpViewNotes)) { TrainingNotesView(ownerKey: ownerKey) }
                } label: {
                    questionLabel(language.text(.helpNotes), systemImage: "book.closed")
                }
                DisclosureGroup {
                    Text(language.text(.helpReminderAnswer).replacingOccurrences(of: "{app}", with: AppMetadata.displayName))
                    NavigationLink(language.text(.helpSetReminders)) { TrainingReminderView() }
                } label: {
                    questionLabel(language.text(.helpReminder), systemImage: "bell")
                }
            }
            Section(language.text(.helpDataSection)) {
                DisclosureGroup {
                    Text(language.text(authState.guestSyncRestriction ?? .helpRestoreAnswer))
                    NavigationLink(language.text(.helpOpenSettings)) { SettingsView(page: .data) }
                } label: {
                    questionLabel(language.text(.helpRestore), systemImage: "arrow.triangle.2.circlepath.icloud")
                }
                NavigationLink {
                    AboutView()
                } label: {
                    questionLabel(language.text(.profileAbout), systemImage: "info.circle")
                }
            }
        }.font(.btBody).tint(.btPrimary)
        .navigationTitle(language.text(.homeHelp)).navigationBarTitleDisplayMode(.inline)
        .cueBackFromUntitledTab(language)
        .toolbar(.hidden, for: .tabBar)
    }

    private func questionLabel(_ title: String, systemImage: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            Image(systemName: systemImage)
                .font(.btSubheadline)
                .symbolRenderingMode(.monochrome)
                .foregroundStyle(Color.btPrimary)
                .frame(width: Spacing.xl)
                .accessibilityHidden(true)
            Text(title)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#Preview("Light") {
    NavigationStack { TrainingHelpView(ownerKey: DeviceGuestIdentity.ownerKey()) }
        .environmentObject(AuthState())
}
#Preview("Dark") {
    NavigationStack { TrainingHelpView(ownerKey: DeviceGuestIdentity.ownerKey()) }
        .environmentObject(AuthState())
        .preferredColorScheme(.dark)
}
