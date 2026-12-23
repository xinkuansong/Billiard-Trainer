import SwiftUI

struct DrillRecordView: View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.dynamicTypeSize) private var typeSize
    let drill: ActiveDrill
    @Bindable var options: DrillRecordOptions
    var displayName: String? = nil
    var sessionHeader: TrainingSessionHeading? = nil
    @Binding var setsData: [DrillSetData]
    /// 本 drill 的训练心得，落 `DrillEntry.note`（契约 §8.7）。
    @Binding var note: String
    var onAddSet: () -> Void
    var onCompleteSet: (Int) -> Void
    var onDeleteSet: ((Int) -> Void)?
    @Binding var restDuration: Int
    var showRestTimerSetting: Bool = true
    /// 多球形 drill 的可选球形；为空表示单球形，不出选择 UI。
    var formationOptions: [DrillFormationOption] = []
    /// 「添加一组」结构化选项（球形 × 杆）；非空时加号出选择菜单。
    var addSetChoices: [DrillAddSetChoice] = []
    var onAddSetChoice: ((DrillAddSetChoice, Int?) -> Void)? = nil

    @State private var isNoteFocused = false
    @State private var showRestPicker = false
    @State private var tutorialDrill: DrillContent?
    @State private var tableDrillContent: DrillContent?
    @State private var showTutorialUnavailable = false
    @Environment(\.colorScheme) private var colorScheme

    private var totalMade: Int {
        setsData.reduce(0) { $0 + $1.madeBalls }
    }

    private var totalTarget: Int {
        setsData.reduce(0) { $0 + $1.targetBalls }
    }

    private var successRate: Double {
        guard totalTarget > 0 else { return 0 }
        return Double(totalMade) / Double(totalTarget)
    }

    private var isAllCompleted: Bool {
        !setsData.isEmpty && setsData.allSatisfy { $0.isCompleted }
    }

    var body: some View {
        ScrollViewReader { proxy in
            recordView(proxy)
        }
    }

    private func recordView(_ proxy: ScrollViewProxy) -> some View {
        ScrollView {
            VStack(spacing: Spacing.lg) {
                sessionHeader
                drillInfoHeader

                noteInputRow

                if showRestTimerSetting {
                    restSettingsRow
                    trainingToggles
                }

                if !formationOptions.isEmpty {
                    formationHint
                }

                BTSetInputGrid(
                    revealScore: { proxy.scrollTo($0) },
                    sets: $setsData,
                    unitLabel: drill.unitLabel,
                    drillID: drill.drillId,
                    onAddSet: onAddSet,
                    onComplete: handleCompleteSet,
                    onDeleteSet: onDeleteSet,
                    showSetTimer: options.showSetTimer,
                    showSuccessRate: options.showSuccessRate,
                    formationOptions: formationOptions,
                    sectionByFormation: true,
                    addSetChoices: addSetChoices,
                    onAddSetChoice: onAddSetChoice
                )

                if totalTarget > 0 {
                    liveStatsBanner
                }

                ballTableSection
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.xxxxl)
            .learnDocumentWidth()
        }
        .background { DailyTableOrientation(landscape: false, allowsTabletRotation: true) }
        .scrollDismissesKeyboard(.interactively)
        .task(id: drill.drillId) {
            tableDrillContent = await DrillContentService.shared.loadDrillFromBundle(id: drill.drillId)
        }
        .onAppear { options.appear() }
        // F-TU-05: keep sheet presentation; unify chrome (close + detent + drag indicator).
        .sheet(item: $tutorialDrill) { content in
            NavigationStack {
                DrillTutorialView(drill: content, inTrainingSheet: true)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button {
                                tutorialDrill = nil
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .symbolRenderingMode(.hierarchical)
                                    .foregroundStyle(.btTextSecondary)
                                    .font(.btTitle2)
                            }
                            .accessibilityLabel(language.text(.tutorialClose))
                            .accessibilityIdentifier("training.tutorial.close")
                        }
                    }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        // F-TU-11: honest feedback when bundle load returns nil
        .alert(language.text(.tutorialUnavailable), isPresented: $showTutorialUnavailable) {
            Button(language.text(.confirm), role: .cancel) {}
        } message: {
            Text(language.text(.tutorialRetry))
        }
    }

    // MARK: - Drill Info Header

    private var drillInfoHeader: some View {
        BTExerciseRow(
            drillName: displayName ?? drill.nameZh,
            drillId: drill.drillId,
            totalSets: setsData.count,
            completedSets: setsData.filter { $0.isCompleted }.count,
            madeBalls: totalMade,
            targetBalls: totalTarget,
            unitLabel: drill.unitLabel,
            accessory: .tutorial,
            onTap: openTutorial
        )
        .accessibilityIdentifier("training.tutorial.open")
    }

    private func openTutorial() {
        let drillId = drill.drillId
        Task {
            let content = await DrillContentService.shared.loadDrillFromBundle(id: drillId)
            await MainActor.run {
                if let content {
                    tutorialDrill = content
                } else {
                    showTutorialUnavailable = true
                }
            }
        }
    }

    // MARK: - Live Stats Banner

    private var liveStatsBanner: some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: isAllCompleted ? BTIcon.completeSeal : BTIcon.chartBarFilled)
                .font(.btStatNumber)
                .foregroundStyle(isAllCompleted ? .btSuccess : .btPrimary)

            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(language.text(isAllCompleted ? .drillFinished : .drillRunning))
                    .font(.btHeadline)
                    .foregroundStyle(.btText)

                HStack(spacing: Spacing.xs) {
                    // F-AT-09: numericText on made/target as well as rate
                    Text(CueGridText(language: language, unitLabel: drill.unitLabel, drillID: drill.drillId)
                        .runningScore(made: totalMade, target: totalTarget))
                        .font(.btCaption)
                        .foregroundStyle(.btTextSecondary)
                        .contentTransition(.numericText())
                        .animation(BTMotion.easeFast, value: totalMade)

                    if totalTarget > 0 {
                        Text("·")
                            .foregroundStyle(.btTextTertiary)
                        Text("\(TrainingSuccessRate.percent(made: totalMade, target: totalTarget) ?? 0)%")
                            .font(.btCaption)
                            .fontWeight(.medium)
                            .foregroundStyle(successRateColor)
                            .contentTransition(.numericText())
                            .animation(BTMotion.easeFast, value: totalMade)
                    }
                }
            }

            Spacer()
        }
        .padding(Spacing.lg)
        .background(isAllCompleted ? Color.btSuccess.opacity(0.1) : Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        .animation(BTMotion.easeFast, value: isAllCompleted)
    }

    // MARK: - Note Input

    private var noteInputRow: some View {
        HStack(alignment: .top, spacing: Spacing.sm) {
            Image(systemName: "doc.text")
                .font(.btCallout)
                .foregroundStyle(.btTextTertiary)

            ZStack(alignment: .topLeading) {
                BTNumberedNoteEditor(text: $note, isFocused: $isNoteFocused,
                                     expandsWithContent: true, identifier: "drillNote.editor",
                                     dismissIdentifier: "drillNote.dismissKeyboard")
                if note.isEmpty {
                    Text(language.text(.writeNotes))
                        .font(.btCallout)
                        .foregroundStyle(.btTextTertiary)
                        .allowsHitTesting(false)
                }
            }
        }
        .padding(Spacing.md)
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        .shadow(
            color: colorScheme == .dark ? .clear : Color.black.opacity(0.04),
            radius: 4, x: 0, y: 1
        )
    }

    private var formationHint: some View {
        let count = formationOptions.count
        let hint = CueGridText(language: language).localized(
            "本动作有 \(count) 个球形。可在未锁定的组中更换球形。",
            "這項練習有 \(count) 個球形。可在未鎖定的組別中更換球形。",
            "This drill has \(count) layouts. Tap an editable layout name to change it."
        )
        return HStack(spacing: Spacing.xs) {
            Image(systemName: "square.stack.3d.up")
                .font(.btCaption)
                .foregroundStyle(.btPrimary)
            Text(hint)
                .font(typeSize.isAccessibilitySize ? .caption : .btCaption)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(.btTextSecondary)
            Spacer()
        }
        .padding(.horizontal, Spacing.sm)
    }

    // MARK: - Rest Settings Row

    private var restSettingsRow: some View {
        let large = typeSize.isAccessibilitySize
        let layout = large ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xs))
                           : AnyLayout(HStackLayout(spacing: Spacing.sm))
        return layout {
            HStack(spacing: Spacing.sm) {
                Image(systemName: "timer")
                    .font(large ? .callout : .btCallout)
                    .foregroundStyle(.btTextSecondary)
                    .accessibilityHidden(true)

                Text(language.text(.restSettings))
                    .font(large ? .callout : .btCallout)
                    .foregroundStyle(.btText)
            }
            if !large { Spacer() }
            HStack(spacing: Spacing.sm) {
                Text(language.restLength(restDuration))
                    .font(large ? .subheadline.weight(.medium) : .btSubheadlineMedium)
                    .foregroundStyle(.btPrimary)
                    .padding(.horizontal, Spacing.sm)
                    .padding(.vertical, Spacing.xs)
                    .background(Color.btPrimary.opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: BTRadius.xs))

                if large { Spacer() }
                Button {
                    showRestPicker = true
                } label: {
                    Text(language.text(.editRest))
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                        .font(large ? .subheadline.weight(.medium) : .btSubheadlineMedium)
                        .foregroundStyle(.btPrimary)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("drillRecord.editRest")
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        .sheet(isPresented: $showRestPicker) {
            restDurationPicker
                .presentationDetents(typeSize.isAccessibilitySize ? [.large] : [.height(360)])
                .presentationDragIndicator(.visible)
        }
    }

    private var restDurationPicker: some View {
        VStack(spacing: Spacing.lg) {
            Text(language.text(.restDuration))
                .font(typeSize.isAccessibilitySize ? .headline : .btHeadline)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Spacing.lg)
                .foregroundStyle(.btText)

            RestDurationWheel(seconds: $restDuration, language: language)
                .frame(height: 216)

            Button {
                showRestPicker = false
            } label: {
                Text(language.text(.confirm))
                    .font(typeSize.isAccessibilitySize ? .headline : .btHeadline)
                    .padding(.vertical, typeSize.isAccessibilitySize ? Spacing.sm : 0)
            }
            .buttonStyle(BTButtonStyle.wrappingPrimary)
            .accessibilityIdentifier("drillRecord.confirmRest")
            .padding(.horizontal, Spacing.xxl)
        }
        .padding(.vertical, Spacing.lg)
    }

    // MARK: - Training Toggles

    private var trainingToggles: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.sm))
            : AnyLayout(HStackLayout(spacing: Spacing.xl))
        return layout {
            toggleItem(label: language.text(.timeSets), isOn: $options.showSetTimer)
            toggleItem(label: language.text(.showRate), isOn: $options.showSuccessRate)
            if !typeSize.isAccessibilitySize { Spacer() }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Spacing.sm)
    }

    private func toggleItem(label: String, isOn: Binding<Bool>) -> some View {
        Button {
            withAnimation(BTMotion.easeFast) {
                isOn.wrappedValue.toggle()
            }
        } label: {
            HStack(spacing: Spacing.xs) {
                BTSelectionIndicator(isSelected: isOn.wrappedValue)
                    .font(.btCaption2)
                    .fontWeight(.bold)
                    .frame(width: 16, height: 16)

                Text(label)
                    .fixedSize(horizontal: false, vertical: true)
                    .font(typeSize.isAccessibilitySize ? .footnote : .btFootnote14)
                    .foregroundStyle(isOn.wrappedValue ? .btText : .btTextSecondary)
            }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(BTPressableStyle.row)
        .accessibilityValue(isOn.wrappedValue ? language.text(.selected) : language.text(.notSelected))
    }

    // MARK: - Ball Table

    private var previewDescription: String {
        if let content = tableDrillContent, content.id == drill.drillId,
           content.description == drill.description,
           let translated = CueDrillText.resolve(drill: content, language: language).landscapeDescription {
            return translated
        }
        return DrillCopyDisplay.text(drill.description, drillID: drill.drillId,
                                     field: "description", orientation: .landscape)
    }

    private var ballTableSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            // F-AT-03: single chevron + rotation; content transition via springPanel
            Button {
                withAnimation(BTMotion.springPanel) {
                    options.showBallTable.toggle()
                }
            } label: {
                HStack(spacing: Spacing.xs) {
                    Text(language.text(.tableLayout))
                        .font(.btSubheadlineMedium)
                        .foregroundStyle(.btText)
                    Image(systemName: BTIcon.chevronDown)
                        .font(.btCaption.weight(.medium))
                        .foregroundStyle(.btTextTertiary)
                        .rotationEffect(.degrees(options.showBallTable ? 180 : 0))
                        .accessibilityHidden(true)
                }
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(BTPressableStyle.row)

            if options.showBallTable {
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    // Live detail preview: true-size balls (ballScale 1.0), full table — not baked 1.8× thumbnails.
                    if let content = tableDrillContent {
                        DrillSceneView(drill: content, preferencePage: .drillRecordPreview)
                    } else {
                        BTBakedDrillTable(drillId: drill.drillId, contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
                    }

                    if !drill.description.isEmpty {
                        Text(previewDescription)
                            .font(.btCaption)
                            .foregroundStyle(.btTextSecondary)
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(Spacing.lg)
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        .shadow(
            color: colorScheme == .dark ? .clear : Color.black.opacity(0.04),
            radius: 4, x: 0, y: 1
        )
    }

    private var successRateColor: Color {
        if successRate >= 0.9 { return .btSuccess }
        if successRate >= 0.7 { return .btPrimary }
        return .btTextSecondary
    }

    // MARK: - Set Completion with Timer

    private func handleCompleteSet(_ index: Int) {
        let duration = options.finishInterval()
        if setsData[index].isCompleted {
            setsData[index].duration = nil
        } else if let duration {
            setsData[index].duration = duration
        }
        onCompleteSet(index)
    }
}

private extension CueLanguage {
    func restLength(_ seconds: Int) -> String {
        countText(seconds == 1 ? .secondOne : .secondOther, seconds)
    }
}

/// The session clock redraws the record every second. Keep the system wheel's
/// rows and scroll position intact during those updates and while it settles.
private struct RestDurationWheel: UIViewRepresentable {
    @Binding var seconds: Int
    let language: CueLanguage
    static let durations = [30, 45, 60, 90, 120]

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UIPickerView {
        let wheel = UIPickerView()
        wheel.delegate = context.coordinator
        wheel.dataSource = context.coordinator
        wheel.accessibilityLabel = language.text(.restDuration)
        if let row = Self.durations.firstIndex(of: seconds) {
            wheel.selectRow(row, inComponent: 0, animated: false)
        }
        return wheel
    }

    func updateUIView(_ wheel: UIPickerView, context: Context) {
        let coordinator = context.coordinator
        let translated = coordinator.owner.language != language
        coordinator.owner = self
        if translated {
            wheel.accessibilityLabel = language.text(.restDuration)
            wheel.reloadAllComponents()
        }
        // A user's gesture can have moved the wheel before the selection
        // delegate fires. Only apply an independent change to the bound value.
        if translated || coordinator.lastValue != seconds {
            coordinator.lastValue = seconds
            if let row = Self.durations.firstIndex(of: seconds) {
                wheel.selectRow(row, inComponent: 0, animated: false)
            }
        }
    }

    @MainActor
    final class Coordinator: NSObject, UIPickerViewDataSource, UIPickerViewDelegate {
        var owner: RestDurationWheel
        var lastValue: Int

        init(_ owner: RestDurationWheel) {
            self.owner = owner
            lastValue = owner.seconds
        }

        func numberOfComponents(in pickerView: UIPickerView) -> Int { 1 }

        func pickerView(_ pickerView: UIPickerView, numberOfRowsInComponent component: Int) -> Int {
            RestDurationWheel.durations.count
        }

        func pickerView(_ pickerView: UIPickerView, titleForRow row: Int, forComponent component: Int) -> String? {
            owner.language.restLength(RestDurationWheel.durations[row])
        }

        func pickerView(_ pickerView: UIPickerView, didSelectRow row: Int, inComponent component: Int) {
            lastValue = RestDurationWheel.durations[row]
            if owner.seconds != lastValue { owner.seconds = lastValue }
        }
    }
}

// MARK: - Preview

#Preview("DrillRecordView Light") {
    DrillRecordPreview()
        .background(Color.btBG)
}

#Preview("DrillRecordView Dark") {
    DrillRecordPreview()
        .background(Color.btBG)
        .preferredColorScheme(.dark)
}

private struct DrillRecordPreview: View {
    @State private var sets: [DrillSetData] = [
        DrillSetData(id: 1, madeBalls: 8, targetBalls: 10, isCompleted: true, isWarmup: true),
        DrillSetData(id: 2, madeBalls: 15, targetBalls: 18, isCompleted: true),
        DrillSetData(id: 3, madeBalls: 13, targetBalls: 18),
        DrillSetData(id: 4, targetBalls: 15),
        DrillSetData(id: 5, targetBalls: 15),
    ]
    @State private var restDuration = 60
    @State private var options = DrillRecordOptions()
    @State private var note = ""

    var body: some View {
        DrillRecordView(
            drill: ActiveDrill(
                drillId: "drill_c023",
                nameZh: "五分点直球",
                description: "母球定点击打目标球进袋",
                coachingPoints: ["保持出杆平稳", "瞄准球的中心"],
                sets: 5,
                ballsPerSet: 15,
                phaseType: "focused",
                phaseZh: "专项训练",
                animation: DrillAnimation(
                    cueBall: BallAnimation(
                        start: CanvasPoint(x: 0.5, y: 0.35),
                        path: [PathPoint(x: 0.5, y: 0.15)]
                    ),
                    targetBall: BallAnimation(
                        start: CanvasPoint(x: 0.5, y: 0.15),
                        path: [PathPoint(x: 0.5, y: -0.02)]
                    ),
                    pocket: "topCenter",
                    cueDirection: CanvasPoint(x: 0, y: -1)
                )
            ),
            options: options,
            setsData: $sets,
            note: $note,
            onAddSet: { sets.append(DrillSetData(id: sets.count + 1, targetBalls: 15)) },
            onCompleteSet: { sets[$0].isCompleted.toggle() },
            onDeleteSet: { sets.remove(at: $0) },
            restDuration: $restDuration,
            formationOptions: [
                DrillFormationOption(token: "manual01", name: "五分点直球 · 球形1"),
                DrillFormationOption(token: "manual02", name: "五分点直球 · 球形2"),
            ]
        )
    }
}
