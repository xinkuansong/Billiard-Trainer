import SwiftUI
import SwiftData

struct ActiveTrainingView: View {
    @Environment(\.cueLanguage) private var language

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
                        currentDrillName: { viewModel.currentDrillName(id: $0, language: $1) },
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
                            viewModel.opensHistoryOnDismiss = true
                            dismiss()
                        }
                    )
                }

                if viewModel.shouldShowRestOverlay && !isKeyboardVisible && !viewModel.isEditingTrainingNote && viewModel.trainingPhase == .active {
                    // Keep the session overlay and actions independent of the dial artwork.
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
                if viewModel.hasStartedTraining && viewModel.invalidScoreCount > 0 {
                    Button(language.text(.continueTraining), role: .cancel) { viewModel.focusInvalidScore() }
                } else {
                    Button(language.text(.continueTraining), role: .cancel) {}
                    Button(language.text(viewModel.hasStartedTraining ? .end : .exit), role: .destructive) {
                        if viewModel.hasStartedTraining {
                            viewModel.endTraining()
                        } else {
                            viewModel.exitUnstartedTraining()
                            dismiss()
                        }
                    }
                }
            } message: {
                if viewModel.hasStartedTraining && viewModel.invalidScoreCount > 0 {
                    Text(ActiveTrainingViewModel.SaveFailure.invalidScores(viewModel.invalidScoreCount).text(in: language))
                } else {
                    Text(language.text(viewModel.hasStartedTraining ? .endTrainingMessage : .exitTrainingMessage))
                }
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
            switch viewModel.mode {
            case .free:
                return language.text(.homeFree)
            case .scheduled(let block) where block.sourceKind == TodayScheduleSourceKind.libraryDrill:
                return language.text(.homeFree)
            case .scheduledSequence(let blocks):
                return language.countText(blocks.count == 1 ? .trainingSequenceOne : .trainingSequenceMany, blocks.count)
            case .plan(_, nil) where language != .simplified:
                return language.text(.homePlanTraining)
            case .scheduled, .plan:
                let recorded = CueRecordText.display(viewModel.trainingTitle, id: viewModel.mode.planId, language: language)
                return viewModel.currentPlanText(language: language).text("nameZh", fallback: recorded)
            }
        case .note:
            return language.text(.trainingNotes)
        case .summary:
            return language.text(.trainingSummary)
        }
    }

    private func displayName(for drill: ActiveDrill) -> String {
        viewModel.currentDrillName(id: drill.id, language: language)
            ?? CueRecordText.display(drill.nameZh, id: drill.drillId, language: language)
    }

    private func buildShareSession() -> TrainingSessionSummary {
        let planName = language.text(viewModel.isPlanMode ? .historyRecord : .homeFree)
        return TrainingSessionSummary(
            date: viewModel.savedSessionDate ?? Date(),
            planName: planName,
            durationMinutes: viewModel.elapsedSeconds / 60,
            completedDrills: viewModel.drills.count,
            totalSets: viewModel.totalSets,
            overallSuccessRate: viewModel.overallSuccessRate,
            drills: viewModel.drillSummaries.map {
                .init(
                    name: viewModel.currentDrillName(id: $0.id, language: language)
                        ?? CueRecordText.display($0.nameZh, id: $0.drillId, language: language),
                    setsCount: $0.sets.count,
                    madeBalls: $0.totalBallsMade,
                    targetBalls: $0.totalBallsPossible,
                    drillId: $0.drillId,
                    sets: $0.sets.map { set in
                        .init(id: set.id, madeBalls: set.madeBalls, targetBalls: set.targetBalls,
                              unitLabel: set.unitLabel)
                    }
                )
            },
            note: viewModel.trainingNote,
            includesNonBallScores: viewModel.includesNonBallScores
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
                            drillName: displayName(for: drill),
                            drillId: drill.drillId,
                            totalSets: sets.count,
                            completedSets: sets.filter(\.isCompleted).count,
                            madeBalls: sets.reduce(0) { $0 + $1.madeBalls },
                            targetBalls: sets.reduce(0) { $0 + $1.targetBalls },
                            unitLabel: drill.unitLabel,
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
                        let options = viewModel.recordOptions(for: drill)
                        DrillRecordView(
                            drill: drill,
                            options: options,
                            displayName: displayName(for: drill),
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
                        .onDisappear {
                            options.disappear(minimized: router.minimizedTrainingVM === viewModel)
                        }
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
        TrainingRestDial(
            time: restTimeFormatted,
            remaining: viewModel.restSecondsRemaining,
            fraction: restProgress,
            numberSize: restNumberSize * 2,
            endLabel: language.text(.restEnded)
        )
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

// MARK: - Rest Dial

private struct TrainingRestDial: View {
    let time: String
    let remaining: Int
    let fraction: CGFloat
    let numberSize: CGFloat
    let endLabel: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    private var progress: CGFloat { min(1, max(0, fraction)) }

    private var tint: Color {
        (1...RestCompletionReminder.countdownSeconds).contains(remaining) ? .btAccent : .btPrimary
    }

    private var steel: AngularGradient {
        let shade = Color.btText
        return AngularGradient(
            colors: [0.24, 0.07, 0.46, 0.16, 0.52, 0.12, 0.24, 0.08, 0.55, 0.14, 0.44, 0.07, 0.24]
                .map { shade.opacity($0) },
            center: .center
        )
    }

    private var bevel: LinearGradient {
        LinearGradient(colors: [.white.opacity(0.55), .clear, .black.opacity(0.48)],
                       startPoint: .top, endPoint: .bottom)
    }

    var body: some View {
        // Keep all markings on the same scale as the dial, independently
        // of the surrounding buttons and their Dynamic Type sizes.
        let diameter: CGFloat = typeSize.isAccessibilitySize ? 240 : 272
        GeometryReader { bounds in
            face
                .frame(width: diameter, height: diameter)
                .scaleEffect(bounds.size.width / diameter, anchor: .topLeading)
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(remaining == 0 ? endLabel : time)
    }

    private var face: some View {
        ZStack {
            bezel
            track
        }
        .aspectRatio(1, contentMode: .fit)
        .overlay {
            Text(time)
                .font(.system(size: numberSize, weight: .medium, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.35)
                .foregroundStyle(.btText)
                .contentTransition(reduceMotion ? .identity : .numericText(countsDown: true))
                .animation(reduceMotion ? nil : BTMotion.easeFast, value: remaining)
                .padding(.horizontal, typeSize.isAccessibilitySize ? Spacing.lg : Spacing.xxxl)
        }
        .padding(Spacing.md)
    }

    // The progress arc follows the layout radius. The 12 pt margin holds
    // the recessed channel, 6 pt steel rim and the cue ball at every angle.
    private var bezel: some View {
        ZStack {
            Circle()
                .fill(Color.btBGSecondary)
                .overlay(Circle().fill(steel))
                .overlay(knurling)
                .overlay(Circle().strokeBorder(bevel, lineWidth: 1))
                .shadow(color: .black.opacity(0.23), radius: 5, y: 3)
                .padding(-Spacing.md)
            Circle()
                .fill(Color.btBG)
                .overlay(Circle().strokeBorder(bevel, lineWidth: 1).rotationEffect(.degrees(180)))
                .padding(-6)
            Circle()
                .fill(Color.btBGSecondary)
                .overlay(Circle().fill(LinearGradient(colors: [.black.opacity(0.14), .clear, .black.opacity(0.08)],
                                                       startPoint: .topLeading, endPoint: .bottomTrailing)))
                .padding(4)
            if !typeSize.isAccessibilitySize {
                ticks
                dialFace
                    .padding(Spacing.xxl)
            }
        }
    }

    private var dialFace: some View {
        ZStack {
            Circle().fill(Color.btBGSecondary)
            Circle().fill(AngularGradient(
                colors: [.clear, .black.opacity(0.08), .clear, .white.opacity(0.07), .clear,
                         .black.opacity(0.09), .clear, .white.opacity(0.07), .clear],
                center: .center
            ))
            Circle().strokeBorder(steel, lineWidth: 0.75)
            Circle().inset(by: 2).strokeBorder(Color.btText.opacity(0.09), lineWidth: 0.5)
            if typeSize <= .xLarge || remaining == 0 {
                VStack {
                    Text(verbatim: AppMetadata.displayName)
                        .font(.system(.caption, design: .rounded, weight: .semibold))
                        .tracking(1)
                        .lineLimit(1)
                        .foregroundStyle(Color.btText.opacity(0.58))
                    Spacer()
                    if remaining == 0 {
                        Text(endLabel)
                            .font(.footnote)
                            .foregroundStyle(.btTextSecondary)
                    } else {
                        diamonds
                    }
                }
                .padding(.vertical, Spacing.xxxl)
            }
        }
    }

    private var diamonds: some View {
        HStack(spacing: Spacing.xs) {
            ForEach(0..<3) { index in
                Rectangle()
                    .fill(index == 1 ? tint : Color.btText.opacity(0.28))
                    .frame(width: 5, height: 5)
                    .rotationEffect(.degrees(45))
            }
        }
    }

    private var track: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: progress)
                .stroke(tint, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Color.clear
                .overlay(alignment: .top) {
                    Circle()
                        .fill(Color.btBallCue)
                        .overlay {
                            Circle().fill(RadialGradient(colors: [.white, .clear, .black.opacity(0.44)],
                                                         center: UnitPoint(x: 0.35, y: 0.28),
                                                         startRadius: 1, endRadius: 10))
                        }
                        .overlay(Circle().strokeBorder(tint, lineWidth: 1))
                        .frame(width: 15, height: 15)
                        .shadow(color: .black.opacity(0.55), radius: 1.5, y: 1)
                        .rotationEffect(.degrees(-360 * Double(progress)))
                        .alignmentGuide(.top) { $0[VerticalAlignment.center] }
                }
                .rotationEffect(.degrees(360 * Double(progress)))
                .opacity(remaining > 0 ? 1 : 0)
        }
        .animation(reduceMotion || remaining == 0 ? nil : BTMotion.easeChrome, value: remaining)
    }

    private var knurling: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2
            context.translateBy(x: size.width / 2, y: size.height / 2)
            for _ in 0..<120 {
                let groove = CGRect(x: -0.75, y: -radius + 1, width: 1.5, height: 4)
                context.fill(Path(groove), with: .color(.black.opacity(0.24)))
                context.fill(Path(groove.offsetBy(dx: 1.5, dy: 0)), with: .color(.white.opacity(0.16)))
                context.rotate(by: .degrees(3))
            }
        }
    }

    private var ticks: some View {
        Canvas { context, size in
            let radius = min(size.width, size.height) / 2
            context.translateBy(x: size.width / 2, y: size.height / 2)
            for index in 0..<60 {
                let major = index.isMultiple(of: 5)
                let width: CGFloat = index.isMultiple(of: 15) ? 4 : (major ? 2.5 : 1)
                let height: CGFloat = major ? 11 : 5
                let top = -radius + 8
                let mark = Path(roundedRect: CGRect(x: -width / 2, y: top, width: width, height: height),
                                cornerRadius: width / 4)
                context.fill(mark, with: .color(Color.btText.opacity(major ? 0.78 : 0.38)))
                context.rotate(by: .degrees(6))
            }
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
    @Environment(\.cueLanguage) private var language
    @Environment(\.dynamicTypeSize) private var typeSize

    // Index aliases once per load. Selection always passes the original drill to the caller.
    private struct Entry: Identifiable {
        let drill: DrillContent
        let names: [String]
        var id: String { drill.id }
    }

    @State private var drills: [Entry] = []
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

    private var filteredDrills: [Entry] {
        guard !searchText.isEmpty else { return drills }
        let query = DrillNameQuery(searchText)
        return drills.filter { query.matches($0.names) }
    }

    var body: some View {
        let matches = filteredDrills
        NavigationStack {
            List(matches) { entry in
                drillRow(entry.drill)
            }
            .listStyle(.plain)
            .searchable(text: $searchText, prompt: language.text(.pickerSearch))
            .navigationTitle(language.text(.pickerTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    let count = selectedDrillIds.count
                    Button(count > 0 ? language.countText(.pickerDoneCount, count) : language.text(.summaryDone)) {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("drillPicker.done")
                }
            }
            .overlay {
                if isLoading {
                    ProgressView()
                        .accessibilityLabel(language.text(.pickerLoading))
                } else if matches.isEmpty {
                    Text(language.text(.libraryEmpty))
                        .font(typeSize.isAccessibilitySize ? .body : .btBody)
                        .foregroundStyle(.btTextSecondary)
                        .multilineTextAlignment(.center)
                        .padding(Spacing.md)
                        .accessibilityIdentifier("drillPicker.empty")
                }
            }
        }
        .task {
            isLoading = true
            let loaded = await DrillContentService.shared.loadFallbackDrills()
            drills = loaded.map { Entry(drill: $0, names: DrillListViewModel.searchableNames($0)) }
            isLoading = false
        }
        .sheet(isPresented: $showSubscription) { SubscriptionView() }
    }

    private func drillRow(_ drill: DrillContent) -> some View {
        let isSelected = selectedDrillIds.contains(drill.id)
        let display = CueDrillText.resolve(drill: drill, language: language)
        let category = DrillCategory(rawValue: drill.category).map { language.libraryCategory($0) } ?? drill.category
        let unit = DrillUnitLabel.label(category: drill.category, subcategory: drill.subcategory)
        let volume = TrainingDoseResolver.resolve(content: drill).volumeText(unitLabel: unit, language: language)
        let original = language != .simplified && !display.isLocalized ? language.text(.planDetailOriginal) : nil
        let status = drill.isPremium ? language.text(subscriptionManager.isPremium ? .proUnlocked : .proLocked) : nil
        let label = language.text(isSelected ? .pickerDeselect : .pickerAdd)
            .replacingOccurrences(of: "{name}", with: display.name)
        let value = [original, category, volume, status].compactMap { $0 }.filter { !$0.isEmpty }
            .joined(separator: ", ")
        let description = rowDescription(name: display.name, original: original, category: category, volume: volume)
        let indicator = Image(systemName: isSelected ? BTIcon.checkmarkCircle : BTIcon.plusCircle)
            .foregroundStyle(isSelected ? Color.btSuccess : Color.btPrimary)

        return Button {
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
            Group {
                if typeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: Spacing.sm) {
                        HStack(spacing: Spacing.sm) {
                            BTDrillListThumbnail(drillId: drill.id)
                            Spacer(minLength: 0)
                            if drill.isPremium { BTProBadge(isUnlocked: subscriptionManager.isPremium) }
                            indicator
                        }
                        description
                    }
                } else {
                    HStack(spacing: Spacing.md) {
                        BTDrillListThumbnail(drillId: drill.id)
                        description
                        VStack(spacing: Spacing.xs) {
                            if drill.isPremium { BTProBadge(isUnlocked: subscriptionManager.isPremium) }
                            indicator
                        }
                        .fixedSize()
                    }
                }
            }
            .padding(Spacing.xs)
            .background(isSelected ? Color.btSuccess.opacity(0.08) : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
            .contentShape(Rectangle())
        }
        // Keep List taps reliable, including the space between the thumbnail and the indicator.
        .buttonStyle(.plain)
        .accessibilityIdentifier("drillPicker.row.\(drill.id)")
        .accessibilityLabel(label)
        .accessibilityValue(value)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func rowDescription(name: String, original: String?, category: String, volume: String) -> some View {
        let accessible = typeSize.isAccessibilitySize
        return VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(name)
                .font(accessible ? .headline : .btHeadline)
                .foregroundStyle(.btText)
            if let original {
                Text(original)
            }
            if volume.isEmpty {
                Text(category)
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: Spacing.sm) {
                        Text(category)
                        Text("·")
                        Text(volume)
                    }
                    .fixedSize()
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(category)
                        Text(volume)
                    }
                }
            }
        }
        .foregroundStyle(.btTextAnnotation)
        .font(accessible ? .caption : .btCaption)
        .lineLimit(nil)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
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
