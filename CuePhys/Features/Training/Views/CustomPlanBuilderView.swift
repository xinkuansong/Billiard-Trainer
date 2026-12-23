import SwiftUI
import SwiftData

// MARK: - Drill Settings Target

private struct DrillSettingsTarget: Identifiable {
    let id: UUID
    let index: Int
    let drillID: String
    let name: String
    /// 遍数倍数（唯一可调项，v34 R9：完整剂量 × N）。
    let rounds: Int
    /// 内容派生的只读展开（已按当前遍数解析）。
    let groups: [ResolvedDose.Group]
    let unitLabel: String
}

// MARK: - Custom Plan Builder View

struct CustomPlanBuilderView: View {
    @StateObject private var viewModel: CustomPlanBuilderViewModel
    @Environment(AppRouter.self) private var router
    @Environment(\.cueLanguage) private var language
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var trainingWriteAction = TrainingForegroundAction()
    @State private var drillSettingsTarget: DrillSettingsTarget?

    init(editingPlanId: UUID? = nil) {
        _viewModel = StateObject(wrappedValue: CustomPlanBuilderViewModel(editingPlanId: editingPlanId))
    }

    var body: some View {
        // A single list lets multiline names and quantities set each row's height.
        List {
            Section {
                planInfoCard
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.btBGSecondary)
            }
            drillListSection
            Section {
                addDrillButton
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.btBGSecondary)
            }
        }
        .listStyle(.insetGrouped)
        .environment(\.editMode, .constant(.active))
        .scrollContentBackground(.hidden)
        .background(.btBG)
        .animation(BTMotion.springPanel, value: viewModel.drillItems.count)
        .navigationTitle(language.text(viewModel.isEditing ? .templateEdit : .homeNewTemplate))
        .navigationBarTitleDisplayMode(.inline)
        .cueBackFromUntitledTab(language)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                saveMenu
            }
        }
        .sheet(isPresented: $viewModel.showDrillPicker) {
            DrillPickerSheet(
                initiallySelectedIds: Set(viewModel.drillItems.map(\.drillId)),
                onSelect: { content in
                    withAnimation(BTMotion.springPanel) {
                        viewModel.addDrill(content)
                    }
                },
                onDeselect: { content in
                    withAnimation(BTMotion.springPanel) {
                        viewModel.removeDrill(drillId: content.id)
                    }
                }
            )
            .modifier(TemplateIssueAlert(error: $viewModel.saveError, active: viewModel.showDrillPicker))
        }
        .sheet(item: $drillSettingsTarget) { target in
            DrillSettingsSheet(
                drillName: CueDrillText.currentName(id: target.drillID, original: target.name, language: language),
                initialRounds: target.rounds,
                groups: target.groups,
                unitLabel: target.unitLabel,
                onSave: { newRounds in
                    withAnimation(BTMotion.springPanel) {
                        viewModel.updateRounds(at: target.index, rounds: newRounds)
                    }
                },
                onDelete: {
                    withAnimation(BTMotion.springPanel) {
                        viewModel.removeDrill(at: target.index)
                    }
                }
            )
        }
        .modifier(TemplateIssueAlert(error: $viewModel.saveError, active: !viewModel.showDrillPicker))
        .task {
            viewModel.loadExistingPlan(context: modelContext)
        }
    }

    // MARK: - Plan Info Card

    private var planInfoCard: some View {
        HStack(spacing: Spacing.md) {
            ZStack {
                Circle()
                    .fill(Color.btBGTertiary)
                    .frame(width: 40, height: 40)
                Image(systemName: BTIcon.pencil)
                    .font(.btCallout)
                    .foregroundStyle(.btTextSecondary)
            }

            VStack(alignment: .leading, spacing: Spacing.xs) {
                TextField(language.text(.templatePlaceholder), text: $viewModel.name)
                    .font(.headline)
                    .foregroundStyle(.btText)
                    .accessibilityLabel(language.text(.libraryTemplateName))
                    .accessibilityIdentifier("customPlanNameField")

                Text("\(language.sets(viewModel.totalSetsCount)) · \(language.countText(viewModel.drillItems.count == 1 ? .homeChooseDrill : .homeChooseDrills, viewModel.drillItems.count))")
                    .font(.footnote)
                    .foregroundStyle(.btTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Spacing.lg)
        .background(.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
    }

    // MARK: - Drill List Section

    private var drillListSection: some View {
        Section {
            if viewModel.drillItems.isEmpty {
                emptyDrillsPlaceholder
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.btBGSecondary)
            } else {
                ForEach(Array(viewModel.drillItems.enumerated()), id: \.element.id) { index, item in
                    drillRow(item: item, index: index)
                        .listRowInsets(EdgeInsets(top: Spacing.sm, leading: Spacing.lg,
                                                bottom: Spacing.sm, trailing: Spacing.sm))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.btBGSecondary)
                }
                .onMove { source, destination in
                    viewModel.moveDrills(from: source, to: destination)
                }
            }
        } header: {
            Text(language.text(.summaryDrills))
                .font(.caption)
                .foregroundStyle(.btTextSecondary)
        }
    }

    private func drillRow(item: CustomDrillItem, index: Int) -> some View {
        let name = CueDrillText.currentName(id: item.drillId, original: item.nameZh, language: language)
        let details = VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(name)
                .font(.headline)
                .foregroundStyle(.btText)
            Text(item.resolved.volumeText(unitLabel: item.unitLabel, language: language))
                .font(.footnote)
                .foregroundStyle(.btTextSecondary)
        }
        .lineLimit(nil)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)

        let settings = Button {
            drillSettingsTarget = DrillSettingsTarget(
                id: item.id,
                index: index,
                drillID: item.drillId,
                name: item.nameZh,
                rounds: item.rounds,
                groups: item.groups,
                unitLabel: item.unitLabel
            )
        } label: {
            Image(systemName: BTIcon.menuCircle)
                .font(.btBody)
                .foregroundStyle(.btTextSecondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(BTPressableStyle.capsule)
        .accessibilityLabel(language.text(.templateSettingsFor).replacingOccurrences(of: "{title}", with: name))
        .accessibilityIdentifier("customPlan.settings.\(item.drillId)")

        return Group {
            if typeSize >= .xxLarge {
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    HStack {
                        BTDrillListThumbnail(drillId: item.drillId)
                        Spacer()
                        settings
                    }
                    details
                }
            } else {
                HStack(spacing: Spacing.sm) {
                    BTDrillListThumbnail(drillId: item.drillId)
                    details
                    settings
                }
            }
        }
    }

    private var emptyDrillsPlaceholder: some View {
        // F-PL-14: reuse BTEmptyState; keep「添加训练项目」as separate section CTA below.
        BTEmptyState(
            icon: BTIcon.emptyDoc,
            title: language.text(.homeTemplateEmpty),
            subtitle: language.text(.templateEmptyHint)
        )
        .padding(.vertical, Spacing.md)
        .frame(maxWidth: .infinity)
        .background(.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
    }

    // MARK: - Add Drill Button

    private var addDrillButton: some View {
        Button {
            viewModel.showDrillPicker = true
        } label: {
            HStack(spacing: Spacing.sm) {
                Image(systemName: BTIcon.plusCircleFilled)
                    .font(.btTitle2)
                    .fontWeight(.regular)
                    .foregroundStyle(.btPrimary)
                Text(language.text(.templateAddDrill))
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(.btPrimary)
            }
            .frame(maxWidth: .infinity)
            .padding(Spacing.lg)
            .background(.btBGSecondary)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        }
        .buttonStyle(BTPressableStyle.row)
        .accessibilityIdentifier("customPlan.addDrill")
    }

    // MARK: - Save Menu

    private var saveMenu: some View {
        Menu {
            Button {
                saveOnly()
            } label: {
                Label(language.text(.templateSaveOnly), systemImage: "square.and.arrow.down")
            }
            .accessibilityIdentifier("customPlan.saveOnly")

            Button {
                saveAndAddToToday()
            } label: {
                Label(language.text(.templateSaveToday), systemImage: "plus.circle")
            }
            .accessibilityIdentifier("customPlan.saveToday")
        } label: {
            Text(language.text(.summarySave))
                .fontWeight(.semibold)
        }
        .accessibilityIdentifier("customPlan.save")
        .disabled(!viewModel.canSave || trainingWriteAction.isPending)
    }

    // MARK: - Actions

    private func saveOnly() {
        trainingWriteAction.submit(context: modelContext, ownerKey: CurrentOwnerContext.shared.ownerKey) {
            if viewModel.save(context: modelContext) != nil { dismiss() }
        }
    }

    private func saveAndAddToToday() {
        guard TrainingWriteAdmission.ownsAdmission(in: modelContext.container) else {
            trainingWriteAction.submit(context: modelContext, ownerKey: CurrentOwnerContext.shared.ownerKey) { saveAndAddToToday() }
            return
        }
        guard let planId = viewModel.saveForScheduling(context: modelContext) else { return }
        do {
            let descriptor = FetchDescriptor<CustomPlan>(predicate: #Predicate { $0.id == planId })
            guard let plan = try modelContext.fetch(descriptor).first else {
                viewModel.saveError = .addToToday(nil)
                return
            }
            _ = try TodayTrainingScheduleService(context: modelContext).addTemplate(plan)
            router.trainingPath = NavigationPath()
            dismiss()
        } catch {
            if viewModel.saveError == nil {
                viewModel.saveError = .addToToday(error as? ProContentAccess.Failure)
            }
        }
    }
}

// MARK: - Drill Settings Sheet

private struct DrillSettingsSheet: View {
    let drillName: String
    @State var rounds: Int
    /// ×1 完整剂量总球数（由打开时的 groups / initialRounds 反推）。
    private let ballsPerPass: Int
    /// 逐球形每轮球数（内容真源派生，用户不可改）。
    let groups: [ResolvedDose.Group]
    let unitLabel: String
    let onSave: (Int) -> Void
    let onDelete: () -> Void
    @Environment(\.cueLanguage) private var language
    @Environment(\.dismiss) private var dismiss

    init(drillName: String, initialRounds: Int, groups: [ResolvedDose.Group], unitLabel: String,
         onSave: @escaping (Int) -> Void, onDelete: @escaping () -> Void) {
        self.drillName = drillName
        self._rounds = State(initialValue: initialRounds)
        self.groups = groups
        self.unitLabel = unitLabel
        self.onSave = onSave
        self.onDelete = onDelete
        let currentTotal = groups.reduce(0) { $0 + $1.rounds * $1.ballsPerRound }
        let divisor = max(1, initialRounds)
        self.ballsPerPass = currentTotal / divisor
    }

    /// 每球形每轮球数（球形顺序同内容 `perFormation`）。
    private var ballsPerRound: [Int] { groups.map(\.ballsPerRound) }

    /// 总球数 = 完整剂量 × 遍数。
    private var totalBalls: Int { ballsPerPass * rounds }

    private var unitLabels: (perSet: CueLanguage.Key, total: CueLanguage.Key) {
        switch unitLabel {
        case "次": return (.templateAttemptsPerSet, .templateTotalAttempts)
        case "局": return (.templateRacksPerSet, .templateTotalRacks)
        default: return (.templateShotsPerSet, .templateTotalShots)
        }
    }

    private var perSetLabel: String {
        let unit = language.text(unitLabels.perSet)
        guard groups.count > 1 else { return unit }
        return language.text(.templateByLayout).replacingOccurrences(of: "{unit}", with: unit)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: Spacing.sm) {
                        // The native control combines its label's descendants on iOS 26.
                        // Keep the visual amount separate so it is not announced twice.
                        doseRow(language.text(.templatePasses), value: "×\(rounds)", highlight: true)
                            .accessibilityHidden(true)
                        Stepper(language.text(.templatePasses), value: $rounds, in: 1...20)
                            .labelsHidden()
                            .fixedSize()
                            .accessibilityValue(String(rounds))
                            .accessibilityIdentifier("customPlan.rounds")
                    }

                    doseRow(perSetLabel, value: ballsPerRound.map(String.init).joined(separator: " / "))
                        .accessibilityElement(children: .combine)
                    doseRow(language.text(unitLabels.total), value: String(totalBalls))
                        .accessibilityElement(children: .combine)
                } header: {
                    Text(drillName)
                        .font(.headline)
                        .foregroundStyle(.btText)
                        .textCase(nil)
                        .lineLimit(nil)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                } footer: {
                    Text(language.text(.templatePassHint))
                        .font(.footnote)
                        .foregroundStyle(.btTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Section {
                    Button(role: .destructive) {
                        onDelete()
                        dismiss()
                    } label: {
                        Label(language.text(.templateRemove), systemImage: "trash")
                    }
                    .accessibilityIdentifier("customPlan.remove")
                }
            }
            .navigationTitle(language.text(.templateSettings))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(language.text(.summaryDone)) {
                        onSave(rounds)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("customPlan.done")
                }
            }
        }
        // F-OV-01: form/settings sheet — medium (+ large) + drag indicator.
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func doseRow(_ label: String, value: String, highlight: Bool = false) -> some View {
        let title = Text(label).foregroundStyle(.btText)
        let amount = Text(value)
            .font(.body.weight(.medium))
            .foregroundStyle(highlight ? Color.btPrimary : Color.btTextSecondary)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.sm) {
                title.fixedSize()
                Spacer(minLength: 0)
                amount.fixedSize()
            }
            VStack(alignment: .leading, spacing: Spacing.xs) {
                title
                amount
            }
            .lineLimit(nil)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Display-only quantities and failures

extension ResolvedDose {
    func volumeText(unitLabel: String, language: CueLanguage) -> String {
        // The one-layout form is already numeric. Preserve sequence vs repetition factor order.
        guard language != .simplified, groups.count > 1 else { return volumeText(unitLabel: unitLabel) }
        let count = totalBalls
        let total: String
        switch unitLabel {
        case "球": total = language.shots(count)
        case "次": total = language.countText(count == 1 ? .homeAttemptOne : .homeAttemptMany, count)
        case "局": total = language.countText(count == 1 ? .homeRackOne : .homeRackMany, count)
        default: return volumeText(unitLabel: unitLabel)
        }
        return "\(language.countText(.planDetailLayouts, groups.count)) · \(total)"
    }
}

private struct TemplateIssueAlert: ViewModifier {
    @Binding var error: CustomPlanBuilderViewModel.SaveIssue?
    let active: Bool
    @Environment(\.cueLanguage) private var language

    func body(content: Content) -> some View {
        content.alert(language.text(titleKey), isPresented: Binding(
            get: { active && error != nil },
            set: { if active && !$0 { error = nil } }
        )) {
            Button(language.text(.acknowledge), role: .cancel) {}
        } message: {
            if let error {
                Text(language.text(messageKey(for: error)))
            }
        }
    }

    private var titleKey: CueLanguage.Key {
        switch error {
        case .addDrill: return .templateAddFailed
        case .addToToday: return .templateScheduledFailed
        default: return .saveFailed
        }
    }

    private func messageKey(for error: CustomPlanBuilderViewModel.SaveIssue) -> CueLanguage.Key {
        switch error {
        case .ownerChanged: return .templateOwnerChanged
        case .incomplete: return .templateIncomplete
        case .storage: return .templateStorage
        case .addDrill(let failure), .access(let failure), .addToToday(.some(let failure)):
            return failure.messageKey
        case .addToToday(nil): return .templateRetryToday
        }
    }
}

// MARK: - Previews

#Preview("New Plan") {
    NavigationStack {
        CustomPlanBuilderView()
    }
    .modelContainer(ModelContainerFactory.makeInMemoryContainer())
    .environment(AppRouter())
}

#Preview("Dark") {
    NavigationStack {
        CustomPlanBuilderView()
    }
    .modelContainer(ModelContainerFactory.makeInMemoryContainer())
    .environment(AppRouter())
    .preferredColorScheme(.dark)
}
