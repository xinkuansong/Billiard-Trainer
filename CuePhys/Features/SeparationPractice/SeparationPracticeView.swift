import SwiftUI
import SwiftData

struct SeparationPracticeView: View {
    @Environment(\.cueLanguage) private var language
    @StateObject private var vm: SeparationPracticeViewModel
    @ObservedObject private var tablePreferences = TablePreferencesStore.shared
    @ObservedObject private var owner = CurrentOwnerContext.shared
    @ObservedObject private var limiter = AngleUsageLimiter.separationTraining
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var subscriptionManager: SubscriptionManager

    @State private var pocketOrientation: PocketDisplay.Orientation = .landscape
    @StateObject private var questionNotices = BTRuleNoticeCenter()
    @StateObject private var resultNotices = BTRuleNoticeCenter()
    @StateObject private var operationNotices = BTRuleNoticeCenter()

    init(is3D: Bool) { _vm = StateObject(wrappedValue: SeparationPracticeViewModel(is3D: is3D)) }
    var body: some View {
        ProAccessGate(requiresPremium: !vm.isBusy && (vm.phase != .settings && vm.record?.configuration.freePractice == true)) {
            content
        }
    }
    private var content: some View {
        Group {
            switch vm.phase {
            case .loading:
                ProgressView(language.text(.positionLoading))
            case .settings:
                SceneTrainingSettings(route: vm.route, configuration: vm.record?.configuration ?? .init(),
                    restarting: vm.record != nil, showsSpinOptions: true,
                    strokePlayback: Binding(get: { vm.playsStroke }, set: { vm.setPlaysStroke($0) }),
                    recoveryIssue: vm.recoveryIssue, onRetryRecovery: vm.retryRecovery,
                    prepareBatch: SeparationQuestionGenerator.Prepared.prepare,
                    onStart: { vm.start($0, prepared: $1) },
                    onCancel: { if !vm.cancelSettings() { dismiss() } })
                    .id(owner.ownerKey)
            default:
                tablePage.overlay {
                    if vm.phase == .summary {
                    Button { vm.reviewLastQuestion() } label: {
                        Color.black.opacity(0.45).ignoresSafeArea()
                    }.buttonStyle(.plain).accessibilityLabel(language.text(.positionReviewLast))
                        .accessibilityIdentifier("separation.reviewLast")
                    if let record = vm.record {
                        TrainingFinishContent(metrics: record.finishMetrics,
                            onRestart: { vm.restart() }, onComplete: { dismiss() })
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("separation.summary")
                    }
                    }
                }
            }
        }
        .onAppear { vm.limiter.isPremium = subscriptionManager.isPremium; vm.attach(context: context) }
        .onReceive(subscriptionManager.$isPremium) { vm.limiter.isPremium = $0; vm.refreshNextQuestion() }
        .onChange(of: limiter.questionsUsedToday) { _, _ in vm.refreshNextQuestion() }
        .onChange(of: owner.ownerKey) { _, _ in vm.ownerChanged() }

        .onChange(of: vm.record?.current?.id, initial: true) { _, questionID in
            guard questionID != nil else { questionNotices.clear(); return }
            questionNotices.show(questionPrompt, tone: .info, priority: .selection)
        }
        // Result feedback is an event, not a persistent copy of the sidebar.
        .onChange(of: resultNoticeID, initial: true) { _, event in
            guard event != nil else { resultNotices.clear(); return }
            resultNotices.show(resultNoticeText, tone: .info, priority: .ruling)
        }
        .onChange(of: vm.notice) { _, event in
            guard let event else { operationNotices.clear(); return }
            operationNotices.show(event.text, tone: .info, priority: .ruling,
                                  localize: language.shotPracticeMessage)
        }
        .onDisappear { questionNotices.clear(); resultNotices.clear(); operationNotices.clear() }
        .overlay(alignment: .topLeading) {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-separation.probe") {
                Color.clear.frame(width: 1, height: 1).accessibilityElement()
                    .accessibilityLabel("分离角测试状态").accessibilityValue(vm.diagnostic)
                    .accessibilityIdentifier("separation.probe").allowsHitTesting(false)
            }
            #endif
        }
        .sheet(isPresented: $vm.needsSubscription, onDismiss: { vm.subscriptionDismissed() }) { SubscriptionView() }
        .alert(language.text(.positionPracticeAlert), isPresented: Binding(get: { vm.message != nil }, set: { if !$0 { vm.message = nil } })) {
            Button(language.text(.summaryDismiss)) { vm.message = nil }
        } message: { Text(language.shotPracticeMessage(vm.message ?? "")) }
    }
    private var questionPrompt: String {
        language.shotPrompt(vm.record?.questionNumber ?? 1, pocket: vm.selectedPocketIndex, orientation: pocketOrientation)
    }
    private var resultNoticeID: String? {
        guard (vm.phase == .result || vm.phase == .aiming || vm.phase == .saveFailed),
              let shot = vm.record?.latestShot else { return nil }
        return "\(shot.id.uuidString):\(vm.record?.showingResult == true)"
    }
    private var resultNoticeText: String {
        guard let record = vm.record, let shot = record.latestShot else { return "" }
        return language.separationResult(score: shot.score, noTrajectory: shot.trajectory.isEmpty,
                                         scratched: shot.pocketedBalls.contains(ShotInput.cueBallName),
                                         specifiedPocket: shot.specifiedPocket, previous: !record.showingResult)
    }
    private var information: [BTTeachingInformation] {
        var result: [BTTeachingInformation] = []
        if let notice = operationNotices.message {
            return [.init(text: language.shotPracticeMessage(notice.text), kind: .notice, symbol: "info.circle", identifier: "separation.notice")]
        }
        if questionNotices.message != nil {
            // Derive the label from the current orientation without restarting its timer.
            result.append(.init(text: questionPrompt, kind: .notice, identifier: "separation.question"))
        }
        if resultNotices.message != nil, !hidesPendingScore, vm.record?.latestShot != nil {
            result.append(.init(text: resultNoticeText, kind: .readout, symbol: "info.circle", identifier: "separation.result"))
        }
        return result
    }
    private var controls: BTTablePlanningControls {
        .init(spinX: Binding(get: { Double(vm.instrumentInput.spinX) }, set: { vm.setSpin($0, Double(vm.input.spinY)) }),
            spinY: Binding(get: { Double(vm.instrumentInput.spinY) }, set: { vm.setSpin(Double(vm.input.spinX), $0) }),
            transparency: Binding(get: { tablePreferences.snapshot(for: vm.preferencePage)[.transparency] },
                set: { tablePreferences.apply(.transparency, value: $0, to: vm.preferencePage) }),
            velocityRange: ShotTuning.velocityRange, instrumentsEnabled: vm.canAdjust,
            showsReadOnlyDemonstration: vm.demonstrationInput != nil,
            assessmentMode: true, allowsAssessmentSpinEditing: true,
            defersStrikeAccessUntilSubmission: false,
            locksSceneInteraction: vm.isBusy, isAnimating: vm.isBusy, allowsObservationWhileAnimating: vm.isTeachingShotRolling, paletteEnabled: false,
            allowsPocketSelection: false, primaryKind: vm.primaryKind,
            primaryEnabled: (vm.isReplaying || !vm.isBusy || vm.phase == .saveFailed)
                && !vm.cameraTransitionBusy && !vm.temporaryTopDownActive,
            onPrimary: {
                if vm.isReplaying { vm.stopPlayback() }
                else if vm.phase == .saveFailed { vm.retrySave() }
                else if vm.phase == .result { vm.next() }
                else { vm.strike() }
            }, onPaletteTap: { _ in },
            menuItems: [
                .init(id: "separation.trainingSettings", group: .practice, title: language.text(.templateSettings), disclosure: true, disabled: vm.isBusy,
                      action: { vm.openSettings() }),
                .init(id: "separation.finish", group: .practice, title: language.text(.positionFinish), disabled: vm.isBusy, action: { vm.finish() })
            ], refreshTrajectory: {}, onLayoutEditingChanged: vm.layoutEditingChanged,
            layoutEditingBlocked: vm.isBusy,
            onSpinChange: { vm.setSpin($0, $1) }, paletteKeys: vm.record?.current.map { ["_\($0.ballNumber)"] } ?? [], maximumPaletteCount: 1)
    }
    private var tablePage: some View {
        BTTeachingTablePage(vm: vm, titleLabel: TrainingProject.separation.displayTitle(language: language), identifier: "separation", preferencePage: vm.preferencePage,
            onTrainingViewChange: { vm.switchTrainingView(to: $0) }, velocity: Binding(get: { Double(vm.instrumentInput.velocity) }, set: { vm.velocity = $0 }),
            planning: controls, information: information, usesStandardTitle: true, fitsLongTitle: true,
            onPocketOrientationChange: { pocketOrientation = $0 },
            pairedLeftContent: { layout in
                AnyView(VStack(spacing: layout.groupSpacing) {
                    // Use the full vacant direction lane without shifting the action slots.
                    VStack(spacing: layout.groupSpacing) {
                        Color.clear.frame(height: layout.topDiameter + 14)
                        BTTeachingAimRulerSpace(layout: layout)
                    }.overlay(alignment: .top) {
                        ViewThatFits(in: .vertical) {
                            sidebarInformation(compact: false)
                            sidebarInformation(compact: true)
                            ScrollView(.vertical) { sidebarInformation(compact: true) }
                                .scrollBounceBehavior(.basedOnSize)
                        }.padding(.bottom, Spacing.sm)
                        .frame(width: layout.columnWidth).frame(maxHeight: .infinity, alignment: .top)
                    }
                    let actions = layout.horizontalActions
                        ? AnyLayout(HStackLayout(spacing: layout.groupSpacing))
                        : AnyLayout(VStackLayout(spacing: layout.groupSpacing))
                    actions {
                        BTHUDCompactAction(title: language.text(vm.playsStroke ? .tableRetryShort : .positionRetryShort), symbol: "arrow.uturn.backward", size: layout.auxiliarySize) { vm.retry() }
                            .disabled(!vm.canRetry)
                            .accessibilityIdentifier("separation.retry")
                            .freeControlItem("shot.undo", key: vm.playsStroke ? .layoutRetryShot : .layoutRetry)
                        if vm.canReplayReference || vm.demonstrationInput != nil {
                            BTPracticeDemonstrationButton(enabled: vm.canReplayReference, size: layout.auxiliarySize,
                                identifier: "separation.referenceReplay", action: vm.replayReference)
                        } else {
                            BTGeometricReferenceButton(tool: vm.geometryReference,
                                enabled: vm.canAdjust && !vm.cameraTransitionBusy,
                                size: layout.auxiliarySize, identifier: "separation.geometry",
                                prepare: { vm.prepareGeometryReference() })
                                .freeControlItem("shot.replay", key: .layoutMeasure)
                        }
                    }
                }.frame(width: layout.columnWidth))
            },
            title: { Text(TrainingProject.separation.displayTitle(language: language)) }, leftContent: { _ in EmptyView() }, status: { EmptyView() })
    }

    private func sidebarInformation(compact: Bool) -> some View {
        VStack(spacing: 0) {
            sidebarMetric(language.text(.positionQuestion), value: (vm.record?.configuration.freePractice == true || !subscriptionManager.isPremium)
                ? "\(vm.record?.questionNumber ?? 1)" : "\(vm.record?.questionNumber ?? 1)/15",
                identifier: "separation.questionInfo", compact: compact)
            sidebarGroupGap
            sidebarMetric(language.text(.positionAverage), value: displayedAverage.map { String(format: "%.1f", $0) } ?? "—",
                          identifier: "separation.averageScore", compact: compact,
                          spokenTitle: language == .english ? language.text(.practiceFirstShotAverage) : nil)
            sidebarGroupGap
            VStack(spacing: 2) {
                Text(language.positionCutAngle(vm.cutAngleDegrees.map { Int($0.rounded()) }))
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                ThicknessOverlapIcon(cutAngle: vm.cutAngleDegrees ?? 0)
                    .opacity(vm.cutAngleDegrees == nil ? 0.3 : 1)
                    .accessibilityHidden(true)
            }
            .font(.btCaption2).monospacedDigit().foregroundStyle(HUDStyle.valueMeasured)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("separation.cutAngle")
            sidebarGroupGap
            VStack(spacing: compact ? 2 : Spacing.xs) {
                routeLegend(language.text(.sceneTarget), color: Color(SeparationRouteStyle.target), dash: SeparationRouteStyle.legendDash)
                if vm.shouldShowReference {
                    routeLegend(language.text(.positionReference), color: Color(SeparationRouteStyle.reference), dash: SeparationRouteStyle.legendDash)
                        .accessibilityIdentifier("separation.referenceLegend")
                        .accessibilityValue(language.text(.positionReferenceHint))
                }
                if vm.record?.latestShot != nil {
                    routeLegend(language.text(.positionActual), color: Color(vm.actualRoutePresentation.color(SeparationRouteStyle.actual)), dash: SeparationRouteStyle.legendDash)
                        .accessibilityIdentifier("separation.actualLegend")
                }
            }
            sidebarGroupGap
            sidebarMetric(language.text(.positionQuestionAverage), value: vm.record?.currentQuestionAverage(
                excluding: hidesPendingScore ? vm.record?.latestShot?.id : nil).map { String(format: "%.1f", $0) } ?? "—",
                          identifier: "separation.questionAverageScore", compact: compact,
                          shortTitle: language == .english ? language.text(.positionQuestionAvgShort) : nil,
                          spokenTitle: language == .english ? language.text(.separationQuestionAverageLabel) : nil)
            sidebarGroupGap
            let previous = vm.record?.latestShot != nil && vm.record?.showingResult == false && !vm.isBusy
            sidebarMetric(language.text(previous ? .positionLastScore : .positionThisScore), value: hidesPendingScore ? "—" : vm.record?.latestShot?.score?.formatted ?? "—",
                          identifier: "separation.latestScore", compact: compact)
        }
        .frame(maxHeight: .infinity, alignment: .top)

    }

    // Spend spare lane height between groups, while keeping each label/value pair together.
    private var sidebarGroupGap: some View {
        Spacer(minLength: 2).frame(minHeight: 2, idealHeight: 2, maxHeight: Spacing.md)
    }


    private var hidesPendingScore: Bool { !vm.isReplaying && vm.phase == .playing }
    private var displayedAverage: Double? {
        guard let record = vm.record else { return nil }
        // The submitted first attempt is persisted before animation. Reveal its grade only after playback.
        if hidesPendingScore, let attempt = record.currentAttempt,
           attempt.id == record.latestShot?.id, let score = attempt.score {
            let count = record.totalScoredCount - 1
            return count > 0 ? (record.totalScoreSum - score.value) / Double(count) : nil
        }
        return record.averageScore
    }

    private func sidebarMetric(_ title: String, value: String, identifier: String, compact: Bool,
                               shortTitle: String? = nil, spokenTitle: String? = nil) -> some View {
        VStack(spacing: compact ? 0 : 2) {
            Text(shortTitle ?? title).font(.btCaption2).foregroundStyle(HUDStyle.labelColor)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(spokenTitle ?? title)
            Text(value).font(.btCaption.weight(.semibold)).monospacedDigit().foregroundStyle(.white).lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }

    private func routeLegend(_ label: String, color: Color, dash: [CGFloat]) -> some View {
        let sample = Path { path in path.move(to: .init(x: 0, y: 1)); path.addLine(to: .init(x: 14, y: 1)) }
            .stroke(color, style: StrokeStyle(lineWidth: 1.5, dash: dash))
            .frame(width: 14, height: 2).accessibilityHidden(true)
        let name = Text(label).font(.btCaption2).foregroundStyle(.white)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.xs) { sample; name }.fixedSize()
            VStack(spacing: 2) {
                sample
                name.multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
        }.accessibilityElement(children: .combine)
    }
}

extension CueLanguage {
    func separationResult(score: SeparationTrajectoryScore?, noTrajectory: Bool, scratched: Bool,
                          specifiedPocket: Bool, previous: Bool) -> String {
        let scratch = scratched || score?.zeroReason == .cuePocketed
        if !scratch && score?.zeroReason == .targetNotPotted { return text(.positionCannotPot) }
        let reason: Key? = scratch ? .multiScratch : (!noTrajectory && !specifiedPocket ? .positionObjectMiss : nil)
        let prefix: Key = previous ? .positionPrevious : .positionCurrent
        let unscored: Key = noTrajectory ? .separationNoContact : .defenseNoScore
        #if DEBUG
        var keys: [Key] = score == nil ? [unscored] : [.separationScoreLine, prefix]
        if let reason { keys.append(reason) }
        let language = presentationLanguage(requiring: keys)
        #else
        let language = CueLanguage.simplified
        #endif
        let description = score.map {
            language.text(.separationScoreLine)
                .replacingOccurrences(of: "{shot}", with: language.text(prefix))
                .replacingOccurrences(of: "{score}", with: $0.formatted)
        } ?? language.text(unscored)
        return description + (reason.map { " · " + language.text($0) } ?? "")
    }
}
