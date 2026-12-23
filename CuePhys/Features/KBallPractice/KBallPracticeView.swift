import SwiftUI
import SwiftData

struct KBallPracticeView: View {
    @Environment(\.cueLanguage) private var language
    @StateObject private var vm: KBallPracticeViewModel
    @ObservedObject private var tablePreferences = TablePreferencesStore.shared
    @ObservedObject private var owner = CurrentOwnerContext.shared
    @ObservedObject private var limiter = AngleUsageLimiter.kBallTraining
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var subscriptionManager: SubscriptionManager

    @StateObject private var questionNotices = BTRuleNoticeCenter()
    @StateObject private var resultNotices = BTRuleNoticeCenter()
    @StateObject private var operationNotices = BTRuleNoticeCenter()
    @State private var pocketOrientation: PocketDisplay.Orientation = .landscape

    init(is3D: Bool) { _vm = StateObject(wrappedValue: KBallPracticeViewModel(is3D: is3D)) }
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
                KBallPracticeSettings(configuration: vm.record?.configuration ?? .init(), restarting: vm.record != nil,
                    recoveryIssue: vm.recoveryIssue, onRetryRecovery: vm.retryRecovery,
                    onStart: { vm.start($0, prepared: $1) },
                    onCancel: { if !vm.cancelSettings() { dismiss() } })
                    .id(owner.ownerKey)
            default:
                tablePage.overlay {
                    if vm.phase == .summary {
                    Button { vm.reviewLastQuestion() } label: {
                        Color.black.opacity(0.45).ignoresSafeArea()
                    }.buttonStyle(.plain).accessibilityLabel(language.text(.positionReviewLast))
                        .accessibilityIdentifier("kBall.reviewLast")
                    if let record = vm.record {
                        TrainingFinishContent(metrics: record.finishMetrics,
                            onRestart: { vm.restart() }, onComplete: { dismiss() })
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("kBall.summary")
                    }
                    }
                }
            }
        }
        .onAppear { vm.limiter.isPremium = subscriptionManager.isPremium; vm.attach(context: context) }
        .onReceive(subscriptionManager.$isPremium) { vm.limiter.isPremium = $0; vm.refreshNextQuestion() }
        .onChange(of: limiter.questionsUsedToday) { _, _ in vm.refreshNextQuestion() }
        .onChange(of: owner.ownerKey) { _, _ in vm.ownerChanged() }
        // Result feedback is an event, not a persistent copy of the sidebar.
        .onChange(of: resultNoticeID, initial: true) { _, event in
            guard event != nil else { resultNotices.clear(); return }
            resultNotices.show(resultNoticeText, tone: .info, priority: .ruling)
        }
        .onChange(of: vm.notice) { _, event in
            guard let event else { operationNotices.clear(); return }
            operationNotices.show(event.text, tone: .info, priority: .ruling,
                                  localize: language.positionMessage)
        }
        .onDisappear { questionNotices.clear(); resultNotices.clear(); operationNotices.clear() }
        .overlay(alignment: .topLeading) {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-kBall.probe") {
                Color.clear.frame(width: 1, height: 1).accessibilityElement()
                    .accessibilityLabel("K球练习测试状态").accessibilityValue(vm.diagnostic)
                    .accessibilityIdentifier("kBall.probe").allowsHitTesting(false)
            }
            #endif
        }
        .sheet(isPresented: $vm.needsSubscription, onDismiss: { vm.subscriptionDismissed() }) { SubscriptionView() }
        .alert(language.text(.positionPracticeAlert), isPresented: Binding(get: { vm.message != nil }, set: { if !$0 { vm.message = nil } })) {
            Button(language.text(.summaryDismiss)) { vm.message = nil }
        } message: { Text(language.positionMessage(vm.message ?? "")) }
    }
    private var questionPrompt: String {
        let rail = vm.record?.current.map { language.contactRail($0.source.rail, required: true) } ?? ""
        let pocket = PocketDisplay.name(index: vm.selectedPocketIndex, orientation: pocketOrientation, language: language)
        return language.text(.contactPrompt)
            .replacingOccurrences(of: "{rail}", with: rail)
            .replacingOccurrences(of: "{pocket}", with: pocket)
    }
    private var resultNoticeID: String? {
        guard (vm.phase == .result || vm.phase == .aiming || vm.phase == .saveFailed),
              let shot = vm.record?.latestShot else { return nil }
        return "\(shot.id.uuidString):\(vm.record?.showingResult == true)"
    }
    private var resultNoticeText: String {
        guard let shot = vm.record?.latestShot else { return "" }
        return language.contactOutcome(previous: vm.record?.showingResult == false,
                                       failure: shot.failure, observedRail: shot.observedRail)
    }
    private var information: [BTTeachingInformation] {
        var result: [BTTeachingInformation] = []
        if let notice = operationNotices.message {
            return [.init(text: language.positionMessage(notice.text), kind: .notice, symbol: "info.circle", identifier: "kBall.notice")]
        }
        if questionNotices.message != nil {
            result.append(.init(text: questionPrompt, kind: .notice, symbol: "info.circle", identifier: "kBall.question"))
        }
        if resultNotices.message != nil, !hidesPendingScore, vm.record?.latestShot != nil {
            result.append(.init(text: resultNoticeText, kind: .readout, symbol: "info.circle", identifier: "kBall.result"))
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
                .init(id: "kBall.trainingSettings", group: .practice, title: language.text(.templateSettings), disclosure: true, disabled: vm.isBusy,
                      action: { vm.openSettings() }),
                .init(id: "kBall.finish", group: .practice, title: language.text(.positionFinish), disabled: vm.isBusy, action: { vm.finish() })
            ], refreshTrajectory: {}, onLayoutEditingChanged: vm.layoutEditingChanged,
            layoutEditingBlocked: vm.isBusy,
            onSpinChange: { vm.setSpin($0, $1) }, paletteKeys: vm.record?.current.map { ["_\($0.ballNumber)", "_\($0.secondBallNumber)"] } ?? [], maximumPaletteCount: 2, paletteRoles: vm.paletteRoles, showsPaletteRoleNumbers: true,
            headerTrailing: vm.record?.configuration.showsRailColors == true
                ? { diameter in AnyView(PracticeRailSequence(segments: vm.record?.current?.railHintSegments ?? [], cueDiameter: diameter, identifier: "kBall.railSequence", lastRailOptional: true)) } : nil)
    }
    private var tablePage: some View {
        BTTeachingTablePage(vm: vm, titleLabel: language.text(.sceneTargetContact), identifier: "kBall", preferencePage: vm.preferencePage,
            onTrainingViewChange: { vm.switchTrainingView(to: $0) }, velocity: Binding(get: { Double(vm.instrumentInput.velocity) }, set: { vm.velocity = $0 }),
            planning: controls, information: information, avoidsNoticeBallOverlap: true, projectsNoticeInStage: true,
            usesStandardTitle: true, fitsLongTitle: true, showsPalette: true,
            onPocketOrientationChange: { pocketOrientation = $0 },
            pairedLeftContent: { layout in
                AnyView(VStack(spacing: layout.groupSpacing) {
                    // Use the full vacant direction lane without shifting the action slots.
                    VStack(spacing: layout.groupSpacing) {
                        Color.clear.frame(height: layout.topDiameter + 14)
                        BTTeachingAimRulerSpace(layout: layout)
                    }.overlay(alignment: .top) {
                        GeometryReader { geometry in
                            ScrollView(.vertical) {
                                sidebarInformation
                                    .frame(minHeight: geometry.size.height, alignment: .top)
                            }.scrollBounceBehavior(.basedOnSize)
                        }.padding(.bottom, Spacing.sm)
                        .frame(width: layout.columnWidth)
                    }
                    let actions = layout.horizontalActions
                        ? AnyLayout(HStackLayout(spacing: layout.groupSpacing))
                        : AnyLayout(VStackLayout(spacing: layout.groupSpacing))
                    actions {
                        BTHUDCompactAction(title: vm.playsStroke ? language.text(.layoutRetryShot) : language.text(.positionRetryShort), symbol: "arrow.uturn.backward", size: layout.auxiliarySize) { vm.retry() }
                            .disabled(!vm.canRetry)
                            .accessibilityIdentifier("kBall.retry")
                            .freeControlItem("shot.undo", key: vm.playsStroke ? .layoutRetryShot : .layoutRetry)
                        if vm.canReplayReference || vm.demonstrationInput != nil {
                            BTPracticeDemonstrationButton(enabled: vm.canReplayReference, size: layout.auxiliarySize,
                                identifier: "kBall.referenceReplay", action: vm.replayReference)
                        } else {
                            BTGeometricReferenceButton(tool: vm.geometryReference,
                                enabled: vm.canAdjust && !vm.cameraTransitionBusy,
                                size: layout.auxiliarySize, identifier: "kBall.geometry",
                                prepare: { vm.prepareGeometryReference() })
                                .freeControlItem("shot.replay", key: .layoutMeasure)
                        }
                    }
                }.frame(width: layout.columnWidth))
            },
            title: { Text(language.text(.sceneTargetContact)) }, leftContent: { _ in EmptyView() }, status: { EmptyView() })
            .task(id: vm.record?.current?.id) {
                // Start the notice lifetime after the table mounts, not during settings/loading.
                await Task.yield()
                guard !Task.isCancelled, vm.phase == .aiming, vm.record?.current != nil else { return }
                questionNotices.show(questionPrompt, tone: .info, priority: .selection)
            }
            .onDisappear { questionNotices.clear() }
    }

    private var sidebarInformation: some View {
        KBallSidebarLayout {
            sidebarMetric(language.text(.positionQuestion), value: (vm.record?.configuration.freePractice == true || !subscriptionManager.isPremium)
                ? "\(vm.record?.questionNumber ?? 1)" : "\(vm.record?.questionNumber ?? 1)/15",
                identifier: "kBall.questionInfo", compact: false)
            sidebarMetric(language.text(.historySuccessRate), value: hidesPendingScore ? "—" : vm.record?.successRate ?? "—",
                          identifier: "kBall.successRate", compact: false)
            VStack(spacing: Spacing.xs) {
                if let question = vm.record?.current {
                    Text(language.contactRail(question.source.rail, required: true))
                        .font(.btCaption2).lineLimit(2).minimumScaleFactor(0.85)
                        .accessibilityIdentifier("kBall.requirement")
                }
                Text(language.positionCutAngle(vm.cutAngleDegrees.map { Int($0.rounded()) })).font(.btCaption2)
                ThicknessOverlapIcon(cutAngle: vm.cutAngleDegrees ?? 0).accessibilityHidden(true)
            }.foregroundStyle(HUDStyle.valueMeasured)
            VStack(spacing: Spacing.xs) {
                if vm.shouldShowReference {
                    routeLegend(language.text(.positionReference), color: Color(SeparationRouteStyle.reference), dash: SeparationRouteStyle.legendDash)
                        .accessibilityIdentifier("kBall.referenceLegend")
                        .accessibilityValue(language.text(.positionReferenceHint))
                }
                if vm.record?.latestShot != nil {
                    routeLegend(language.text(.positionActual), color: Color(vm.actualRoutePresentation.color(SeparationRouteStyle.actual)), dash: SeparationRouteStyle.legendDash)
                }
            }
            sidebarMetric(vm.record?.latestShot != nil && vm.record?.showingResult == false ? language.text(.contactPreviousResult) : language.text(.contactCurrentResult),
                          value: hidesPendingScore || vm.record?.latestShot == nil ? "—" : (vm.record?.latestShot?.failure == nil ? language.text(.contactWon) : language.text(.contactLost)),
                          identifier: "kBall.resultValue", compact: false)
        }
    }
    private var hidesPendingScore: Bool { !vm.isReplaying && vm.phase == .playing }

    private func sidebarMetric(_ title: String, value: String, identifier: String, compact: Bool) -> some View {
        VStack(spacing: compact ? 0 : 2) {
            Text(title).font(.btCaption2).foregroundStyle(HUDStyle.labelColor)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Text(value).font(.btCaption.weight(.semibold)).monospacedDigit().foregroundStyle(.white).lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }

    private func routeLegend(_ label: String, color: Color, dash: [CGFloat]) -> some View {
        let swatch = Path { path in path.move(to: .init(x: 0, y: 1)); path.addLine(to: .init(x: 14, y: 1)) }
            .stroke(color, style: StrokeStyle(lineWidth: 1.5, dash: dash))
            .frame(width: 14, height: 2).accessibilityHidden(true)
        let name = Text(label).font(.btCaption2).foregroundStyle(.white)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.xs) { swatch; name }.fixedSize()
            VStack(spacing: 2) {
                swatch
                name.multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
        }.accessibilityElement(children: .combine)
    }
}

/// Measures uncompressed groups first, then spends spare lane height between them.
/// A short window scrolls the information without moving or obscuring the action slots.
private struct KBallSidebarLayout: Layout {
    private func sizes(_ subviews: Subviews, width: CGFloat?) -> [CGSize] {
        subviews.map { $0.sizeThatFits(.init(width: width, height: nil)) }
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = sizes(subviews, width: proposal.width)
        let minimum = sizes.reduce(CGFloat.zero) { $0 + $1.height } + CGFloat(max(0, sizes.count-1))*2
        return .init(width: proposal.width ?? sizes.map(\.width).max() ?? 0,
                     height: max(minimum, proposal.height ?? minimum))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = sizes(subviews, width: bounds.width)
        let extra = bounds.height-sizes.reduce(CGFloat.zero) { $0+$1.height }
        let gap = min(Spacing.md, max(2, extra/CGFloat(max(1, sizes.count-1))))
        var y = bounds.minY
        for (index, view) in subviews.enumerated() {
            view.place(at: .init(x: bounds.midX, y: y), anchor: .top,
                       proposal: .init(width: bounds.width, height: sizes[index].height))
            y += sizes[index].height+gap
        }
    }
}

extension CueLanguage {
    /// The selected cushion is counted even when the cue ball meets the second ball
    /// on the way in. Do not derive this label from the number of completed bounces.
    func contactRail(_ number: Int, required: Bool) -> String {
        switch number {
        case 1: text(required ? .contactRequiredOne : .contactRailOne)
        case 2: text(required ? .contactRequiredTwo : .contactRailTwo)
        case 3: text(required ? .contactRequiredThree : .contactRailThree)
        default: self == .simplified && required ? "要求：—" : "—"
        }
    }

    func contactOutcome(previous: Bool, failure: KBallJudgement.Failure?, observedRail: Int?) -> String {
        let result: String
        if let failure {
            let reason: String
            switch failure {
            case .firstContact: reason = text(.positionWrongFirst)
            case .pocket: reason = text(.positionFirstMiss)
            case .missingK: reason = text(.contactMissed)
            case .incomplete: reason = text(.contactIncomplete)
            case .railOrder: reason = text(.contactWrongOrder)
            case .railFacts: reason = text(.contactUnknownRail)
            case .rail:
                // Zero is the judge's sentinel for a nonmatching wall, not a count.
                if let observedRail {
                    reason = observedRail == 0 ? text(.contactOtherRail) : text(.contactWrongRailCount)
                        .replacingOccurrences(of: "{count}", with: String(observedRail))
                } else { reason = text(.contactWrongRail) }
            }
            result = text(.contactFailure).replacingOccurrences(of: "{reason}", with: reason)
        } else { result = text(.contactSuccess) }
        return text(.contactOutcome)
            .replacingOccurrences(of: "{shot}", with: text(previous ? .positionPrevious : .positionCurrent))
            .replacingOccurrences(of: "{result}", with: result)
    }
}
