import SwiftUI
import SwiftData

struct ActiveTrainingView: View {
    @Environment(\.cueLanguage) private var language

    private var planText: CuePlanText {
        guard case .scheduled(let block) = viewModel.mode,
              block.sourceKind == TodayScheduleSourceKind.officialLesson,
              let id = block.planID else { return .resolve(planID: "", language: language) }
        return .resolve(planID: id, language: language)
    }

    @StateObject var viewModel: ActiveTrainingViewModel
    @Environment(AppRouter.self) private var router
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .largeTitle) private var restNumberSize: CGFloat = 32.0
    @ScaledMetric(relativeTo: .largeTitle) private var ringDiameter: CGFloat = 200.0
    @State private var showShareView = false
    @State private var isKeyboardVisible = false
    @State private var swipeStartDrillIndex: Int?
    /// F-AT-04: brief shrink-toward-floating-pill transition when minimizing.
    @State private var isMinimizing = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NavigationStack {
            ZStack {
                Color.btBG.ignoresSafeArea()

                switch viewModel.trainingPhase {
                case .active:
                    activePhaseContent
                case .note:
                    TrainingNoteView(
                        note: $viewModel.trainingNote,
                        onSkip: { viewModel.skipNote() },
                        onComplete: { viewModel.submitNote() }
                    )
                case .summary:
                    TrainingSummaryView(
                        elapsedSeconds: viewModel.elapsedSeconds,
                        drillCount: viewModel.drills.count,
                        totalSets: viewModel.totalSets,
                        totalBallsMade: viewModel.totalBallsMade,
                        overallSuccessRate: viewModel.overallSuccessRate,
                        drillSummaries: viewModel.drillSummaries,
                        trainingNote: viewModel.trainingNote,
                        planText: planText,
                        onSave: {
                            // F-TS-02: Summary owns success toast + dismiss; return persistence result.
                            await viewModel.saveTrainingAwaitingAdmission(context: modelContext)
                            return viewModel.didSaveSuccessfully
                        },
                        onGenerateShareImage: {
                            // Summary persists first (DR-079); this only presents the card.
                            showShareView = true
                        },
                        onViewHistory: {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                router.switchTab(.history)
                            }
                        }
                    )
                }

                if viewModel.shouldShowRestOverlay && !isKeyboardVisible && !viewModel.isEditingTrainingNote && viewModel.trainingPhase == .active {
                    // F-CL-04: keep W2-6 rest overlay chrome (dual rings, end state,
                    // numericText, card shell). Shared `BTRestTimer` lacks those;
                    // swapping would regress W2-6 — document instead of hard-replace.
                    restCountdownOverlay
                        .transition(.opacity)
                }

            }
            .btTrainingPillOverlay(isPresented: viewModel.showsMinimizedRestChip && !isKeyboardVisible && !viewModel.isEditingTrainingNote && viewModel.trainingPhase == .active,
                                   position: viewModel.restPillPosition) {
                if viewModel.showsMinimizedRestChip && !isKeyboardVisible && !viewModel.isEditingTrainingNote && viewModel.trainingPhase == .active { minimizedRestChip }
            }
            // F-AT-04: shrink toward the bottom-trailing floating pill when minimizing.
            .scaleEffect(isMinimizing ? 0.92 : 1, anchor: .bottomTrailing)
            .opacity(isMinimizing ? 0.5 : 1)
            .animation(BTMotion.springPanel, value: viewModel.trainingPhase)
            .animation(BTMotion.springPanel, value: viewModel.isRestTimerActive)
            .animation(BTMotion.springPanel, value: viewModel.isRestOverlayMinimized)
            .navigationTitle(phaseTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(
                viewModel.trainingPhase == .active && !viewModel.drills.isEmpty && !viewModel.isLoading
                    ? .hidden : .visible,
                for: .navigationBar
            )
            .toolbar {
                if viewModel.trainingPhase == .active {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(language.text(.end)) {
                            if viewModel.elapsedSeconds > 0 || !viewModel.drills.isEmpty {
                                viewModel.showEndConfirm = true
                            } else {
                                dismiss()
                            }
                        }
                        .foregroundStyle(.btDestructive)
                    }

                    if !viewModel.isPlanMode {
                        ToolbarItem(placement: .primaryAction) {
                            Button {
                                viewModel.showDrillPicker = true
                            } label: {
                                Label(language.text(.add), systemImage: "plus")
                            }
                        }
                    }
                }

                if viewModel.trainingPhase == .note {
                    ToolbarItem(placement: .cancellationAction) {
                        Button {
                            viewModel.resumeTraining()
                        } label: {
                            HStack(spacing: Spacing.xs) {
                                Image(systemName: BTIcon.chevronLeft)
                                    .fontWeight(.semibold)
                                Text(language.text(.back))
                            }
                        }
                    }
                }
            }
            .alert(language.text(viewModel.hasStartedTraining ? .askEndTraining : .askExitTraining), isPresented: $viewModel.showEndConfirm) {
                Button(language.text(.continueTraining), role: .cancel) {}
                Button(language.text(viewModel.hasStartedTraining ? .end : .exit), role: .destructive) {
                    if viewModel.hasStartedTraining {
                        viewModel.endTraining()
                    } else {
                        viewModel.exitUnstartedTraining()
                        dismiss()
                    }
                }
            } message: {
                Text(language.text(viewModel.hasStartedTraining ? .endTrainingMessage : .exitTrainingMessage))
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
                isKeyboardVisible = true
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                isKeyboardVisible = false
            }
            .sheet(isPresented: $viewModel.isEditingTrainingNote, onDismiss: {
                isKeyboardVisible = false
            }) {
                TrainingNoteDraftView(
                    note: viewModel.trainingNote,
                    onCancel: { viewModel.finishEditingTrainingNote() },
                    onSave: { viewModel.saveTrainingNote($0) }
                )
            }
            .sheet(isPresented: $viewModel.showDrillPicker) {
                DrillPickerSheet(
                    initiallySelectedIds: Set(viewModel.drills.map(\.drillId)),
                    onSelect: { viewModel.addDrill($0) },
                    onDeselect: { viewModel.removeDrill(drillId: $0.id) }
                )
            }
            .alert(language.text(.saveFailed), isPresented: Binding(
                get: { viewModel.saveFailure != nil },
                set: { if !$0 { viewModel.saveFailure = nil } }
            )) {
                Button(language.text(.acknowledge), role: .cancel) {}
            } message: {
                if let failure = viewModel.saveFailure {
                    Text(failure.text(in: language))
                }
            }
            .sheet(isPresented: $showShareView) {
                TrainingShareView(session: buildShareSession())
            }
        }
        .interactiveDismissDisabled()
        .onChange(of: viewModel.isRestTimerActive) { _, isActive in
            UIApplication.shared.isIdleTimerDisabled = isActive
        }
        .onChange(of: scenePhase) { _, newPhase in
            viewModel.restAppActivityChanged(active: newPhase == .active)
        }
        .task {
            await viewModel.loadDrills()
            // Resuming a minimized lesson re-runs this task with the existing session.
            if viewModel.isPlanMode && !viewModel.drills.isEmpty && !viewModel.hasStartedTimer {
                viewModel.startTimer()
            }
        }
        .onDisappear {
            if !router.isTrainingMinimized {
                viewModel.cleanup()
            }
        }
    }

    private var phaseTitle: String {
        switch viewModel.trainingPhase {
        case .active:
            return planText.text("nameZh", fallback: viewModel.trainingTitle)
        case .note:
            return language.text(.trainingNotes)
        case .summary:
            return language.text(.trainingSummary)
        }
    }

    private func buildShareSession() -> TrainingSessionSummary {
        let planName: String
        if viewModel.isPlanMode {
            planName = "训练记录"
        } else {
            planName = "自由训练"
        }
        return TrainingSessionSummary(
            date: Date(),
            planName: planName,
            durationMinutes: viewModel.elapsedSeconds / 60,
            completedDrills: viewModel.drills.count,
            totalSets: viewModel.totalSets,
            overallSuccessRate: viewModel.overallSuccessRate,
            drills: viewModel.drillSummaries.map {
                .init(
                    name: $0.nameZh,
                    setsCount: $0.sets.count,
                    madeBalls: $0.totalBallsMade,
                    targetBalls: $0.totalBallsPossible,
                    drillId: $0.drillId,
                    sets: $0.sets.map { set in
                        .init(id: set.id, madeBalls: set.madeBalls, targetBalls: set.targetBalls)
                    }
                )
            },
            note: viewModel.trainingNote
        )
    }

    // MARK: - Active Phase Content

    private var activePhaseContent: some View {
        Group {
            if viewModel.isLoading {
                ProgressView()
            } else if viewModel.drills.isEmpty {
                emptyState
            } else if viewModel.showingOverview {
                overviewContent
            } else {
                drillRecordContent
            }
        }
    }

    // MARK: - Overview Content

    private var overviewContent: some View {
        VStack(spacing: 0) {
            frostedTopBar.btTrainingPillObstacle(edge: .top)

            ScrollView {
                VStack(spacing: Spacing.md) {
                    if typeSize.isAccessibilitySize {
                        TrainingSessionHeading(title: phaseTitle, index: nil, count: viewModel.drills.count)
                            .padding(.horizontal, Spacing.lg)
                    }
                    ForEach(Array(viewModel.drills.enumerated()), id: \.element.id) { index, drill in
                        let sets = index < viewModel.drillSetsData.count ? viewModel.drillSetsData[index] : []
                        BTExerciseRow(
                            drillName: planText.drillName(id: drill.drillId, original: drill.nameZh, language: language),
                            drillId: drill.drillId,
                            totalSets: sets.count,
                            completedSets: sets.filter(\.isCompleted).count,
                            madeBalls: sets.reduce(0) { $0 + $1.madeBalls },
                            targetBalls: sets.reduce(0) { $0 + $1.targetBalls },
                            onTap: {
                                viewModel.currentDrillIndex = index
                                withAnimation(BTMotion.springPanel) {
                                    viewModel.showingOverview = false
                                }
                            }
                        )
                    }
                    .padding(.horizontal, Spacing.lg)
                }
                .padding(.top, Spacing.md)
                .padding(.bottom, Spacing.xxxl)
            }

            if !isKeyboardVisible {
                bottomToolbar.btTrainingPillObstacle()
            }
        }
    }

    // MARK: - Timer Section

    private var timerSection: some View {
        VStack(spacing: Spacing.md) {
            if viewModel.isTimerSkipped {
                HStack(spacing: Spacing.sm) {
                    Image(systemName: BTIcon.clockPause)
                        .foregroundStyle(.btTextTertiary)
                    Text(language.text(.timerSkipped))
                        .font(.btSubheadline)
                        .foregroundStyle(.btTextTertiary)

                    Button(language.text(.restore)) {
                        viewModel.unskipTimer()
                    }
                    .buttonStyle(.plain)
                    .font(.btCaption)
                    .foregroundStyle(.btPrimary)
                }
                .padding(.vertical, Spacing.md)
            } else {
                Text(viewModel.formattedTime)
                    .font(.system(size: 48, weight: .light, design: .monospaced))
                    .foregroundStyle(.btText)
                    .contentTransition(.numericText())
                    .animation(.default, value: viewModel.elapsedSeconds)

                HStack(spacing: Spacing.xxl) {
                    Button {
                        viewModel.toggleTimer()
                    } label: {
                        HStack(spacing: Spacing.sm) {
                            Image(systemName: viewModel.isTimerRunning ? "pause.fill" : "play.fill")
                                .font(.btFootnote14)
                            Text(language.text(viewModel.isTimerRunning ? .pause : .resume))
                                .font(.btSubheadlineMedium)
                        }
                        .foregroundStyle(.btPrimary)
                        .padding(.horizontal, Spacing.lg)
                        .padding(.vertical, Spacing.sm)
                        .background(Color.btPrimary.opacity(0.1))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        viewModel.skipTimer()
                    } label: {
                        HStack(spacing: Spacing.sm) {
                            Image(systemName: BTIcon.forward)
                                .font(.btCaption)
                            Text(language.text(.skipTimer))
                                .font(.btSubheadlineMedium)
                        }
                        .foregroundStyle(.btTextSecondary)
                        .padding(.horizontal, Spacing.lg)
                        .padding(.vertical, Spacing.sm)
                        .background(.btBGTertiary)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(Spacing.lg)
        .frame(maxWidth: .infinity)
        .background(.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.lg))
    }

    // MARK: - Frosted Top Bar

    @ViewBuilder
    private var frostedTopBar: some View {
        if typeSize.isAccessibilitySize {
            accessibleTrainingBar
        } else {
            standardTrainingBar
        }
    }

    // Keep the live readings pinned. The course title and drill position
    // travel with the page so even a multi-line title leaves room to type.
    private var accessibleTrainingBar: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(spacing: Spacing.sm) {
                if viewModel.isTimerSkipped {
                    Text(language.text(.timerSkipped))
                        .font(.subheadline)
                        .foregroundStyle(.btTextTertiary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("activeTraining.timer")
                    Spacer(minLength: 0)
                    Button { viewModel.unskipTimer() } label: {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.btTitle)
                            .foregroundStyle(.btPrimary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(language.text(.restoreTimer))
                    .accessibilityIdentifier("activeTraining.restoreTimer")
                    .accessibilityShowsLargeContentViewer {
                        Label(language.text(.restoreTimer), systemImage: "clock.arrow.circlepath")
                    }
                } else {
                    trainingTimerLabel(showsTimerIcon: false)
                    Spacer(minLength: 0)
                    timerToggle
                }
            }
            HStack(spacing: Spacing.sm) {
                let progress = viewModel.showingOverview ? "" : viewModel.currentSetProgressText(language: language)
                if !progress.isEmpty {
                    Text(progress)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.btPrimary)
                        .monospacedDigit()
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("activeTrainingSetProgress")
                }
                Spacer(minLength: 0)
                restButton
                moreButton
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.xs)
        .background(.ultraThinMaterial)
    }

    private var standardTrainingBar: some View {
        VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                trainingTopBarRow(showsStandaloneEnd: true)
                trainingTopBarRow(showsStandaloneEnd: false)
                if viewModel.isTimerSkipped {
                    trainingTopBarRow(showsStandaloneEnd: false, showsTimerIcon: false)
                }
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.vertical, Spacing.md)

            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text(phaseTitle)
                        .accessibilityIdentifier("activeTraining.title")
                        .font(.btHeadline)
                        .foregroundStyle(.btText)
                    let progress = viewModel.showingOverview ? "" : viewModel.currentSetProgressText(language: language)
                    if !progress.isEmpty {
                        Text(progress)
                            .font(.btSubheadlineMedium)
                            .foregroundStyle(.btPrimary)
                            .monospacedDigit()
                            .accessibilityIdentifier("activeTrainingSetProgress")
                    }
                }
                Spacer()
                // Overview describes the whole session; drill pages retain their position.
                if viewModel.showingOverview || viewModel.drills.count > 1 {
                    Text(viewModel.showingOverview
                         ? language.drillCount(viewModel.drills.count)
                         : "\(viewModel.currentDrillIndex + 1) / \(viewModel.drills.count)")
                        .font(.btCaption2)
                        .foregroundStyle(.white)
                        .monospacedDigit()
                        .fixedSize()
                        .padding(.horizontal, Spacing.sm)
                        .padding(.vertical, Spacing.xs)
                        .background(Color.btPrimary)
                        .clipShape(Capsule())
                        .accessibilityLabel(viewModel.showingOverview
                            ? language.drillCount(viewModel.drills.count)
                            : language.progress(.drillProgress, index: viewModel.currentDrillIndex + 1,
                                                count: viewModel.drills.count))
                }
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.bottom, Spacing.md)
        }
        .background(.ultraThinMaterial)
    }

    private func trainingTopBarRow(showsStandaloneEnd: Bool, showsTimerIcon: Bool = true) -> some View {
        HStack(spacing: Spacing.sm) {
            trainingTimerLabel(showsTimerIcon: showsTimerIcon)

            Spacer(minLength: Spacing.sm)

            HStack(spacing: Spacing.sm) {
                timerToggle
                restButton
                moreButton
                if showsStandaloneEnd {
                    // 紧凑宽度下由“更多”中的同一动作承载，省出的 52pt 留给完整计时。
                    Button { viewModel.showEndConfirm = true } label: {
                        Image(systemName: BTIcon.stopCircle)
                            .font(.btTitle)
                            .foregroundStyle(.btTextSecondary)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(BTPressableStyle.row)
                    .accessibilityLabel(language.text(.endTraining))
                    .accessibilityIdentifier("activeTraining.end")
                }
            }
        }
    }

    private var timerToggle: some View {
        Button {
            viewModel.toggleTimer()
            if viewModel.isTimerRunning {
                withAnimation(BTMotion.springPanel) {
                    viewModel.showingOverview = false
                }
            }
        } label: {
            Image(systemName: viewModel.isTimerRunning ? "pause.circle" : "play.circle")
                .font(typeSize.isAccessibilitySize ? .btTitle : .btTitle2)
                .foregroundStyle(.btTextSecondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(language.text(viewModel.isTimerRunning ? .pauseTimer : .resumeTimer))
        .accessibilityIdentifier("activeTraining.timerToggle")
        .accessibilityShowsLargeContentViewer {
            Label(language.text(viewModel.isTimerRunning ? .pauseTimer : .resumeTimer),
                  systemImage: viewModel.isTimerRunning ? "pause.circle" : "play.circle")
        }
    }

    @ViewBuilder
    private var restButton: some View {
        if viewModel.isRestTimerActive {
            Button {
                if viewModel.isRestOverlayMinimized {
                    viewModel.expandRestOverlay()
                } else {
                    viewModel.skipRestTimer()
                }
            } label: {
                Text("\(viewModel.restSecondsRemaining)s")
                    .font(typeSize.isAccessibilitySize
                          ? .caption.bold() : .system(size: 15, weight: .bold, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(.btWarning)
                    .fixedSize()
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                language.restAction(expand: viewModel.isRestOverlayMinimized,
                                    seconds: viewModel.restSecondsRemaining)
            )
            .accessibilityIdentifier("activeTraining.rest")
            .accessibilityShowsLargeContentViewer {
                Label(language.restAction(expand: viewModel.isRestOverlayMinimized,
                                          seconds: viewModel.restSecondsRemaining), systemImage: BTIcon.timer)
            }
        } else {
            Button { viewModel.startRestTimer(requestNotificationPermission: true) } label: {
                Image(systemName: BTIcon.timer)
                    .font(typeSize.isAccessibilitySize ? .btTitle : .btHeadline)
                    .foregroundStyle(.btTextSecondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(language.text(.restSettings))
            .accessibilityShowsLargeContentViewer {
                Label(language.text(.restSettings), systemImage: BTIcon.timer)
            }
            .accessibilityIdentifier("activeTraining.rest")
        }
    }

    @ViewBuilder
    private func trainingMenuLabel(_ title: String, icon: String) -> some View {
        if typeSize.isAccessibilitySize {
            Text(title)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            Label(title, systemImage: icon)
        }
    }

    private var moreButton: some View {
        BTCompactMenu {
            BTCompactMenuAction { viewModel.showEndConfirm = true } label: {
                trainingMenuLabel(language.text(.endTraining), icon: BTIcon.stopCircle)
            }
            if !viewModel.isTimerSkipped {
                BTCompactMenuAction { viewModel.skipTimer() } label: {
                    trainingMenuLabel(language.text(.skipTimer), icon: BTIcon.forward)
                }
            } else {
                BTCompactMenuAction { viewModel.unskipTimer() } label: {
                    trainingMenuLabel(language.text(.restoreTimer), icon: "clock")
                }
            }
        } label: {
            Image(systemName: BTIcon.menu)
                .font(typeSize.isAccessibilitySize ? .btTitle : .btHeadline)
                .foregroundStyle(.btTextSecondary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(BTPressableStyle.row)
        .accessibilityLabel(language.text(.moreOptions))
        .accessibilityIdentifier("activeTraining.more")
        .accessibilityShowsLargeContentViewer {
            Label(language.text(.moreOptions), systemImage: BTIcon.menu)
        }
    }

    @ViewBuilder
    private func trainingTimerLabel(showsTimerIcon: Bool) -> some View {
        if viewModel.isTimerSkipped {
            HStack(spacing: Spacing.sm) {
                if showsTimerIcon {
                    Image(systemName: BTIcon.clockPause)
                        .font(.btTitle2)
                        .foregroundStyle(.btTextTertiary)
                        .frame(width: 44, height: 44)
                        .accessibilityHidden(true)
                }
                Text(language.text(.timerSkipped))
                    .font(.btSubheadline)
                    .foregroundStyle(.btTextTertiary)
                    .lineLimit(1)
                    .accessibilityIdentifier("activeTraining.timer")
                Button { viewModel.unskipTimer() } label: {
                    Text(language.text(.restore))
                        .font(.btCaption)
                        .foregroundStyle(.btPrimary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .fixedSize(horizontal: true, vertical: false)
        } else {
            Text(viewModel.formattedTime)
                .font(typeSize.isAccessibilitySize
                      ? .title2.bold() : .system(size: 28, weight: .bold, design: .monospaced))
                .foregroundStyle(.btPrimary)
                .monospacedDigit()
                .fixedSize()
                .contentTransition(.numericText())
                .animation(.default, value: viewModel.elapsedSeconds)
                .accessibilityIdentifier("activeTraining.timer")
                .accessibilityLabel(language.timeLabel(.trainingTime, time: viewModel.formattedTime))
        }
    }

    // MARK: - Drill Record Content

    private var drillRecordContent: some View {
        VStack(spacing: 0) {
            frostedTopBar.btTrainingPillObstacle(edge: .top)

            TabView(selection: $viewModel.currentDrillIndex) {
                ForEach(Array(viewModel.drills.enumerated()), id: \.element.id) { index, drill in
                    ProAccessGate(requiresPremium: !viewModel.hasStartedDrill(at: index) && viewModel.drillRequiresPremium(at: index)) {
                    DrillRecordView(
                        drill: drill,
                        displayName: planText.drillName(id: drill.drillId, original: drill.nameZh, language: language),
                        sessionHeader: typeSize.isAccessibilitySize
                            ? TrainingSessionHeading(title: phaseTitle, index: index, count: viewModel.drills.count)
                            : nil,
                        setsData: viewModel.setsBinding(for: index),
                        note: viewModel.noteBinding(for: index),
                        onAddSet: { viewModel.addSet(drillIndex: index) },
                        onCompleteSet: { setIndex in viewModel.completeSet(drillIndex: index, setIndex: setIndex) },
                        onDeleteSet: { setIndex in viewModel.deleteSet(drillIndex: index, setIndex: setIndex) },
                        restDuration: $viewModel.restDuration,
                        formationOptions: viewModel.formationOptions(at: index),
                        addSetChoices: viewModel.addSetChoices(at: index),
                        onAddSetChoice: { choice, shotIndex in
                            viewModel.addSet(drillIndex: index, choice: choice, shotIndex: shotIndex)
                        }
                    )
                    }
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(maxHeight: .infinity)
            .simultaneousGesture(
                DragGesture(minimumDistance: 30)
                    .onChanged { _ in
                        if swipeStartDrillIndex == nil {
                            swipeStartDrillIndex = viewModel.currentDrillIndex
                        }
                    }
                    .onEnded { value in
                        defer { swipeStartDrillIndex = nil }
                        guard !isKeyboardVisible, swipeStartDrillIndex == 0,
                              value.translation.width > 60,
                              abs(value.translation.width) > abs(value.translation.height) * 1.5 else { return }
                        withAnimation(BTMotion.springPanel) {
                            viewModel.showingOverview = true
                        }
                    }
            )

            if !isKeyboardVisible {
                bottomToolbar.btTrainingPillObstacle()
            }
        }
    }

    private func phaseIcon(_ type: String) -> String {
        switch type {
        case "warmup":   return "flame"
        case "focused":  return "target"
        case "combined": return "square.grid.3x3"
        case "review":   return "pencil.and.list.clipboard"
        default:         return "circle.fill"
        }
    }

    // MARK: - Bottom Toolbar

    private var bottomToolbar: some View {
        HStack(spacing: 0) {
            // F-AT-12 / F-AT-04: BTIcon.minus + spring handoff into minimized chrome
            toolbarItem(icon: BTIcon.minus, label: language.text(.minimize)) {
                minimizeActiveTraining()
            }
            .accessibilityLabel(language.text(.minimizeTraining))
            .accessibilityIdentifier("activeTraining.minimize")
            .accessibilityShowsLargeContentViewer {
                Label(language.text(.minimizeTraining), systemImage: BTIcon.minus)
            }

            Spacer()

            BTCompactMenu {
                BTCompactMenuAction { viewModel.showEndConfirm = true } label: {
                    trainingMenuLabel(language.text(.endTraining), icon: BTIcon.stopCircle)
                }
                if !viewModel.isTimerSkipped {
                    BTCompactMenuAction { viewModel.skipTimer() } label: {
                        trainingMenuLabel(language.text(.skipTimer), icon: BTIcon.forward)
                    }
                }
            } label: {
                toolbarLabel(icon: BTIcon.menu, label: language.text(.more), tint: .btTextSecondary)
            }
            .buttonStyle(BTPressableStyle.row)
            .accessibilityLabel(language.text(.moreOptions))
            .accessibilityIdentifier("activeTraining.toolbarMore")
            .accessibilityShowsLargeContentViewer {
                Label(language.text(.moreOptions), systemImage: BTIcon.menu)
            }

            Spacer()

            VStack(spacing: Spacing.xs) {
                Button {
                    viewModel.showDrillPicker = true
                } label: {
                    Image(systemName: BTIcon.plus)
                }
                .buttonStyle(BTButtonStyle.iconCircle)
                .accessibilityLabel(language.text(.addDrill))
                .accessibilityIdentifier("activeTraining.add")
                .accessibilityShowsLargeContentViewer {
                    Label(language.text(.addDrill), systemImage: BTIcon.plus)
                }
                if !typeSize.isAccessibilitySize {
                    Text(language.text(.add))
                        .font(.btMicro)
                        .foregroundStyle(.btPrimary)
                        .accessibilityHidden(true)
                }
            }

            Spacer()

            toolbarItem(icon: BTIcon.editPad, label: language.text(.notes)) {
                viewModel.editTrainingNote()
            }
            .accessibilityLabel(language.text(.editNotes))
            .accessibilityIdentifier("activeTraining.notes")
            .accessibilityShowsLargeContentViewer {
                Label(language.text(.editNotes), systemImage: BTIcon.editPad)
            }

            Spacer()

            toolbarItem(
                icon: BTIcon.arrowLeftRight,
                label: language.text(.switchView),
                tint: .btPrimary
            ) {
                withAnimation(BTMotion.springPanel) {
                    viewModel.showingOverview.toggle()
                }
            }
            .accessibilityLabel(language.text(viewModel.showingOverview ? .showDrill : .showOverview))
            .accessibilityIdentifier("activeTraining.switch")
            .accessibilityShowsLargeContentViewer {
                Label(language.text(viewModel.showingOverview ? .showDrill : .showOverview),
                      systemImage: BTIcon.arrowLeftRight)
            }
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.sm)
        .background {
            if colorScheme == .dark {
                Color.btBGSecondary
            } else {
                Rectangle().fill(.ultraThinMaterial)
            }
        }
        .overlay(alignment: .top) {
            if colorScheme == .dark {
                Color.btSeparator.frame(height: 0.5)
            }
        }
    }

    private func toolbarItem(icon: String, label: String, tint: Color = .btTextSecondary, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            toolbarLabel(icon: icon, label: label, tint: tint)
        }
        .buttonStyle(BTPressableStyle.row)
    }

    // At accessibility sizes keep the recording area available. Each icon
    // exposes its full action name both to VoiceOver and on long press.
    private func toolbarLabel(icon: String, label: String, tint: Color) -> some View {
        VStack(spacing: Spacing.xs) {
            Image(systemName: icon)
                .font(typeSize.isAccessibilitySize ? .btTitle : .btTitle2)
                .frame(height: 28)
            if !typeSize.isAccessibilitySize {
                Text(label).font(.btMicro)
            }
        }
        .foregroundStyle(tint)
        .frame(minWidth: 56, minHeight: 44)
        .contentShape(Rectangle())
    }

    // MARK: - Rest Countdown Overlay

    private var restCountdownOverlay: some View {
        ZStack {
            Color.black.opacity(0.32)
                .ignoresSafeArea()
            ViewThatFits(in: .vertical) {
                restCard.fixedSize(horizontal: false, vertical: true)
                ScrollView { restCard }
                    .scrollBounceBehavior(.basedOnSize)
            }
            .frame(maxWidth: .infinity)
            .background(Color.btBGSecondary)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.lg))
            .shadow(color: .black.opacity(0.15), radius: 20, x: 0, y: 8)
            .padding(.horizontal, Spacing.lg)
        }
    }

    private var restCard: some View {
        let actions = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Spacing.md))
            : AnyLayout(HStackLayout(spacing: Spacing.md))
        return VStack(spacing: 0) {
            restOverlayTitleBar
            Color.btSeparator.frame(height: 0.5)
            restDial
                .padding(.horizontal, Spacing.lg)
                .padding(.top, Spacing.xxl)
                .padding(.bottom, Spacing.xxxl)
            actions {
                restActionButton("+30S", primary: false) { viewModel.addRestTime(30) }
                    .accessibilityIdentifier("+30S")
                    .accessibilityLabel(language.text(.extendRest))
                restActionButton(language.text(.finishRest), primary: true) { viewModel.skipRestTimer() }
            }
            .disabled(viewModel.restSecondsRemaining <= 0)
            .opacity(viewModel.restSecondsRemaining > 0 ? 1 : 0.4)
            .padding(.horizontal, Spacing.xxl)
            .padding(.bottom, Spacing.xxl)
        }
    }

    // The standard primary and secondary styles have a fixed 52 pt height.
    // Keep the same press feedback and colours when a label needs more room.
    private func restActionButton(_ title: String, primary: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(primary ? Color.white : Color.btPrimary)
                .padding(.vertical, Spacing.sm)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(primary ? Color.btPrimary : Color.clear, in: RoundedRectangle(cornerRadius: BTRadius.sm))
                .overlay {
                    if !primary {
                        RoundedRectangle(cornerRadius: BTRadius.sm).strokeBorder(Color.btPrimary, lineWidth: 1)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(BTPressableStyle.row)
    }

    private var restDial: some View {
        ZStack {
            Circle()
                .stroke(Color.btSeparator.opacity(0.3), lineWidth: 12)

            Circle()
                .trim(from: 0, to: restProgress)
                .stroke(
                    Color.btPrimary,
                    style: StrokeStyle(lineWidth: 12, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: viewModel.restSecondsRemaining)

            Circle()
                .stroke(Color.btSeparator.opacity(0.15), lineWidth: 10 / 0.75)
                .scaleEffect(0.75)

            Circle()
                .trim(from: 0, to: restProgress)
                .stroke(
                    Color.btWarning,
                    style: StrokeStyle(lineWidth: 10 / 0.75, lineCap: .round)
                )
                .scaleEffect(0.75)
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: viewModel.restSecondsRemaining)
            VStack(spacing: Spacing.xs) {
                Text(restTimeFormatted)
                    .font(.system(size: restNumberSize, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.btText)
                    .contentTransition(.numericText())
                    .animation(.default, value: viewModel.restSecondsRemaining)
                // The heading already gives the status at accessibility sizes.
                if !typeSize.isAccessibilitySize {
                    Text(language.text(viewModel.restSecondsRemaining > 0 ? .restBetweenSets : .restEnded))
                        .font(.footnote)
                        .foregroundStyle(.btTextSecondary)
                        .multilineTextAlignment(.center)
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        // Reserve space for both actions on short screens when the heading wraps.
        // Only the decorative rings are capped. The time still scales with Dynamic Type.
        .frame(maxWidth: min(ringDiameter, 232))
    }

    private var restOverlayTitleBar: some View {
        HStack(spacing: Spacing.sm) {
            Text(language.text(typeSize.isAccessibilitySize && viewModel.restSecondsRemaining <= 0
                               ? .restEnded : .restBetweenSets))
                .font(.headline)
                .foregroundStyle(.btText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: Spacing.sm)
            Button {
                viewModel.minimizeRestOverlay()
            } label: {
                HStack(spacing: Spacing.xs) {
                    Image(systemName: BTIcon.chevronDown)
                    if !typeSize.isAccessibilitySize { Text(language.text(.minimize)) }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.btPrimary)
                .padding(.horizontal, Spacing.sm)
                .frame(minHeight: 28)
                .background(Color.btPrimaryMuted, in: Capsule())
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(BTPressableStyle.capsule)
            .accessibilityLabel(language.text(.minimizeRest))
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.top, Spacing.lg)
        .padding(.bottom, Spacing.md)
    }

    /// Collapsed rest chrome — session page only, not the cross-tab pill.
    private var minimizedRestChip: some View {
        BTTrainingPill(title: language.text(.rest), icon: BTIcon.timer, time: restTimeFormatted,
                       tint: .btWarning, foreground: .black) {
            viewModel.expandRestOverlay()
        }
        .accessibilityLabel(language.timeLabel(.expandRest, time: restTimeFormatted))
        .accessibilityIdentifier("activeTraining.restPill")
    }


    /// F-AT-04: session chrome handoff into the floating pill (other tabs).
    private func minimizeActiveTraining() {
        withAnimation(BTMotion.springPanel) {
            isMinimizing = true
            router.minimizeTraining(viewModel)
        }
        // Let the shrink-toward-pill read before the cover slides away (chrome ≤300ms).
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            dismiss()
        }
    }

    private var restProgress: CGFloat {
        guard viewModel.restTotalSeconds > 0 else { return 0 }
        return CGFloat(viewModel.restSecondsRemaining) / CGFloat(viewModel.restTotalSeconds)
    }

    private var restTimeFormatted: String {
        let m = viewModel.restSecondsRemaining / 60
        let s = viewModel.restSecondsRemaining % 60
        return "\(m):\(String(format: "%02d", s))"
    }

    // MARK: - Empty State (Free Mode)

    private var emptyState: some View {
        VStack(spacing: Spacing.xl) {
            timerSection
                .padding(.horizontal, Spacing.lg)
                .padding(.top, Spacing.md)

            Spacer()

            BTEmptyState(
                icon: "plus.circle",
                title: language.text(.addDrill),
                subtitle: language.text(.emptyTraining),
                action: {
                    viewModel.showDrillPicker = true
                }
            )

            Spacer()
        }
    }
}

// MARK: - Scrollable Session Heading

struct TrainingSessionHeading: View {
    let title: String
    let index: Int?
    let count: Int
    @Environment(\.cueLanguage) private var language

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.sm) {
                heading
                Spacer(minLength: 0)
                drillPosition
            }
            VStack(alignment: .leading, spacing: Spacing.xs) {
                heading
                drillPosition
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var heading: some View {
        Text(title)
            .font(.headline)
            .foregroundStyle(.btText)
            .accessibilityIdentifier("activeTraining.title")
    }

    @ViewBuilder
    private var drillPosition: some View {
        if index == nil || count > 1 {
            Text(index.map { "\($0 + 1) / \(count)" } ?? language.drillCount(count))
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.btPrimary)
                .accessibilityLabel(index.map {
                    language.progress(.drillProgress, index: $0 + 1, count: count)
                } ?? language.drillCount(count))
                .accessibilityIdentifier("activeTraining.drillPosition")
        }
    }
}

// MARK: - Drill Picker Sheet

struct DrillPickerSheet: View {
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @State private var showSubscription = false
    @Environment(\.dismiss) private var dismiss
    @State private var drills: [DrillContent] = []
    @State private var searchText = ""
    @State private var isLoading = true
    /// Selected drill ids — toggle add/remove on each tap.
    @State private var selectedDrillIds: Set<String>

    let onSelect: (DrillContent) -> Void
    let onDeselect: (DrillContent) -> Void

    init(
        initiallySelectedIds: Set<String> = [],
        onSelect: @escaping (DrillContent) -> Void,
        onDeselect: @escaping (DrillContent) -> Void
    ) {
        self._selectedDrillIds = State(initialValue: initiallySelectedIds)
        self.onSelect = onSelect
        self.onDeselect = onDeselect
    }

    private var filteredDrills: [DrillContent] {
        if searchText.isEmpty { return drills }
        return drills.filter {
            $0.nameZh.localizedCaseInsensitiveContains(searchText) ||
            $0.nameEn.localizedCaseInsensitiveContains(searchText)
        }
    }

    var body: some View {
        NavigationStack {
            List(filteredDrills) { drill in
                let isSelected = selectedDrillIds.contains(drill.id)
                Button {
                    guard isSelected || subscriptionManager.accessDecision(requiresPremium: drill.isPremium) == .allowed else {
                        showSubscription = true
                        return
                    }
                    withAnimation(BTMotion.easeFast) {
                        if isSelected {
                            selectedDrillIds.remove(drill.id)
                            onDeselect(drill)
                        } else {
                            selectedDrillIds.insert(drill.id)
                            onSelect(drill)
                        }
                    }
                } label: {
                    HStack(spacing: Spacing.md) {
                        BTDrillListThumbnail(drillId: drill.id)

                        VStack(alignment: .leading, spacing: Spacing.xs) {
                            Text(drill.nameZh)
                                .font(.btHeadline)
                                .foregroundStyle(.btText)

                            HStack(spacing: Spacing.sm) {
                                Text(DrillCategory(rawValue: drill.category)?.nameZh ?? drill.category)
                                    .font(.btCaption)
                                    .foregroundStyle(.btTextSecondary)

                                Text("·")
                                    .foregroundStyle(.btTextTertiary)

                                Text(TrainingDoseResolver.resolve(content: drill).volumeText(
                                    unitLabel: DrillUnitLabel.label(category: drill.category,
                                                                    subcategory: drill.subcategory)
                                ))
                                    .font(.btCaption)
                                    .foregroundStyle(.btTextTertiary)
                            }
                        }

                        Spacer()

                        if drill.isPremium { BTProBadge(isUnlocked: subscriptionManager.isPremium) }

                        Image(systemName: isSelected ? BTIcon.checkmarkCircle : BTIcon.plusCircle)
                            .foregroundStyle(isSelected ? Color.btSuccess : Color.btPrimary)
                    }
                    .padding(.vertical, Spacing.xs)
                    .padding(.horizontal, Spacing.xs)
                    .background(isSelected ? Color.btSuccess.opacity(0.08) : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
                    // Plain buttons otherwise ignore the transparent Spacer on wide rows.
                    .contentShape(Rectangle())
                }
                // List rows need .plain for reliable hit-testing; toggle feedback is the
                // plus→checkmark + row tint (press scale via BTPressableStyle breaks List taps).
                .buttonStyle(.plain)
                .accessibilityLabel(isSelected ? "取消选择\(drill.nameZh)" : "添加\(drill.nameZh)")
            }
            .listStyle(.plain)
            .searchable(text: $searchText, prompt: "搜索训练动作")
            .navigationTitle("选择训练动作")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    let count = selectedDrillIds.count
                    Button("完成\(count > 0 ? "(\(count))" : "")") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .overlay {
                if isLoading {
                    ProgressView()
                }
            }
        }
        .task {
            isLoading = true
            drills = await DrillContentService.shared.loadFallbackDrills()
            isLoading = false
        }
        .sheet(isPresented: $showSubscription) { SubscriptionView() }
    }
}

// MARK: - Previews

private let previewPlanDrills = [
    TodayDrillItem(
        id: "warmup_drill_c006",
        drillId: "drill_c006",
        nameZh: "握杆稳定性训练",
        phaseType: "warmup",
        phaseZh: "热身",
        phaseIcon: "flame",
        plannedSets: PlannedTrainingSet.uniform(rounds: 3, targetBalls: 10),
        volumeText: "3 轮 × 10 球",
        isCompleted: false
    ),
    TodayDrillItem(
        id: "focused_drill_c011",
        drillId: "drill_c011",
        nameZh: "近台底袋直线",
        phaseType: "focused",
        phaseZh: "专项训练",
        phaseIcon: "target",
        plannedSets: PlannedTrainingSet.uniform(rounds: 3, targetBalls: 10),
        volumeText: "3 轮 × 10 球",
        isCompleted: false
    ),
    TodayDrillItem(
        id: "focused_drill_c023",
        drillId: "drill_c023",
        nameZh: "五分点直球",
        phaseType: "focused",
        phaseZh: "专项训练",
        phaseIcon: "target",
        plannedSets: PlannedTrainingSet.uniform(rounds: 5, targetBalls: 15),
        volumeText: "5 轮 × 15 球",
        isCompleted: false
    ),
]

#Preview("Plan Mode - Light") {
    ActiveTrainingView(
        viewModel: ActiveTrainingViewModel(mode: .plan(drills: previewPlanDrills, planId: "plan_beginner_12w"))
    )
    .environment(AppRouter())
}

#Preview("Plan Mode - Dark") {
    ActiveTrainingView(
        viewModel: ActiveTrainingViewModel(mode: .plan(drills: previewPlanDrills, planId: "plan_beginner_12w"))
    )
    .environment(AppRouter())
    .preferredColorScheme(.dark)
}

#Preview("Free Mode") {
    ActiveTrainingView(
        viewModel: ActiveTrainingViewModel(mode: .free)
    )
    .environment(AppRouter())
}

#Preview("Free Mode - Dark") {
    ActiveTrainingView(
        viewModel: ActiveTrainingViewModel(mode: .free)
    )
    .environment(AppRouter())
    .preferredColorScheme(.dark)
}
