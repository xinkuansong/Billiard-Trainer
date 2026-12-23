import SwiftUI
import SwiftData

struct TwoBallPracticeView: View {
    @Environment(\.cueLanguage) private var language
    @StateObject private var vm: TwoBallPracticeViewModel
    @ObservedObject private var tablePreferences = TablePreferencesStore.shared
    @ObservedObject private var owner = CurrentOwnerContext.shared
    @ObservedObject private var limiter = AngleUsageLimiter.twoBallTraining
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var subscriptionManager: SubscriptionManager

    @StateObject private var questionNotices = BTRuleNoticeCenter()
    @StateObject private var resultNotices = BTRuleNoticeCenter()
    @StateObject private var operationNotices = BTRuleNoticeCenter()
    @State private var pocketOrientation: PocketDisplay.Orientation = .landscape

    init(is3D: Bool) { _vm = StateObject(wrappedValue: TwoBallPracticeViewModel(is3D: is3D)) }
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
                    twoBallMode: $vm.selectedMode,
                    recoveryIssue: vm.recoveryIssue, onRetryRecovery: vm.retryRecovery,
                    prepareBatch: TwoBallQuestionPreparer.Prepared.prepare,
                    onStart: { vm.start($0, prepared: $1) },
                    onCancel: { if !vm.cancelSettings() { dismiss() } })
                    .id(owner.ownerKey)
            default:
                tablePage.overlay {
                    if vm.phase == .summary {
                    Button { vm.reviewLastQuestion() } label: {
                        Color.black.opacity(0.45).ignoresSafeArea()
                    }.buttonStyle(.plain).accessibilityLabel(language.text(.positionReviewLast))
                        .accessibilityIdentifier("twoBall.reviewLast")
                    if let record = vm.record {
                        TrainingFinishContent(metrics: record.finishMetrics,
                            onRestart: { vm.restart() }, onComplete: { dismiss() })
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("twoBall.summary")
                    }
                    }
                }
            }
        }
        .task { await TwoBallQuestionPreparer.prewarm() }
        .onAppear { vm.limiter.isPremium = subscriptionManager.isPremium; vm.attach(context: context) }
        .onReceive(subscriptionManager.$isPremium) { vm.limiter.isPremium = $0; vm.refreshNextQuestion() }
        .onChange(of: limiter.questionsUsedToday) { _, _ in vm.refreshNextQuestion() }
        .onChange(of: owner.ownerKey) { _, _ in vm.ownerChanged() }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
            TwoBallBankStore.releaseDecodedShards()
        }

        .onChange(of: vm.record?.current?.id, initial: true) { _, questionID in
            guard questionID != nil else { questionNotices.clear(); return }
            questionNotices.show(questionPrompt, tone: .info, priority: .selection)
        }
        .onChange(of: vm.record?.current?.routeIndex) { _, _ in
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
                                  localize: language.positionMessage)
        }
        .onDisappear { questionNotices.clear(); resultNotices.clear(); operationNotices.clear() }
        .overlay(alignment: .topLeading) {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-twoBall.probe") {
                Color.clear.frame(width: 1, height: 1).accessibilityElement()
                    .accessibilityLabel("两球走位测试状态").accessibilityValue(vm.diagnostic)
                    .accessibilityIdentifier("twoBall.probe").allowsHitTesting(false)
            }
            #endif
        }
        .sheet(isPresented: $vm.needsSubscription, onDismiss: { vm.subscriptionDismissed() }) { SubscriptionView() }
        .alert(language.text(.positionPracticeAlert), isPresented: Binding(get: { vm.message != nil }, set: { if !$0 { vm.message = nil } })) {
            Button(language.text(.summaryDismiss)) { vm.message = nil }
        } message: { Text(language.positionMessage(vm.message ?? "")) }
    }
    private var questionPrompt: String {
        language.twoBallPrompt(first: vm.selectedPocketIndex, second: vm.record?.current?.secondPocket ?? 0,
                               orientation: pocketOrientation)
    }
    private var resultNoticeID: String? {
        guard (vm.phase == .result || vm.phase == .aiming || vm.phase == .saveFailed),
              let shot = vm.record?.latestShot else { return nil }
        return "\(shot.id.uuidString):\(vm.record?.showingResult == true)"
    }
    private var resultNoticeText: String {
        guard let shot = vm.record?.latestShot else { return "" }
        let previous = vm.record?.showingResult == false && !vm.isReplaying
        return language.twoBallResult(shot, mode: vm.mode, previous: previous)
    }
    private var showsPreviousScore: Bool {
        vm.record?.latestShot != nil && vm.record?.showingResult == false && !vm.isBusy
    }
    private var latestScoreTitle: String {
        language.text(showsPreviousScore ? .positionLastScore : .positionThisScore)
    }
    private var shortScoreTitle: String? {
        guard language == .english else { return nil }
        return language.text(showsPreviousScore ? .tablePreviousShort : .tableScore)
    }
    private var information: [BTTeachingInformation] {
        var result: [BTTeachingInformation] = []
        if let notice = operationNotices.message {
            return [.init(text: language.positionMessage(notice.text), kind: .notice, symbol: "info.circle", identifier: "twoBall.notice")]
        }
        if questionNotices.message != nil {
            result.append(.init(text: questionPrompt, kind: .notice, symbol: "info.circle", identifier: "twoBall.question"))
        }
        if resultNotices.message != nil, !hidesPendingScore, vm.record?.latestShot != nil {
            result.append(.init(text: resultNoticeText, kind: .readout, symbol: "info.circle", identifier: "twoBall.result",
                detailText: vm.mode == .free ? vm.record?.latestShot?.positionDetails(in: language) : nil))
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
                .init(id: "twoBall.trainingSettings", group: .practice, title: language.text(.templateSettings), disclosure: true, disabled: vm.isBusy,
                      action: { vm.openSettings() }),
                .init(id: "twoBall.finish", group: .practice, title: language.text(.positionFinish), disabled: vm.isBusy, action: { vm.finish() })
            ], refreshTrajectory: {}, onLayoutEditingChanged: vm.layoutEditingChanged,
            layoutEditingBlocked: vm.isBusy,
            onSpinChange: { vm.setSpin($0, $1) }, paletteKeys: vm.record?.current.map { ["_\($0.ballNumber)", "_\($0.secondBallNumber)"] } ?? [], maximumPaletteCount: 2, paletteRoles: vm.paletteRoles, showsPaletteRoleNumbers: true)
    }
    private var tablePage: some View {
        BTTeachingTablePage(vm: vm, titleLabel: language.text(.sceneTwoBall), identifier: "twoBall", preferencePage: vm.preferencePage,
            onTrainingViewChange: { vm.switchTrainingView(to: $0) }, velocity: Binding(get: { Double(vm.instrumentInput.velocity) }, set: { vm.velocity = $0 }),
            planning: controls, information: information, avoidsNoticeBallOverlap: true, projectsNoticeInStage: true,
            permitsHorizontalNoticeClearance: true, usesStandardTitle: true, fitsLongTitle: true, showsPalette: true,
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
                        BTHUDCompactAction(title: language.text(vm.playsStroke ? .tableRetryShort : .positionRetryShort), symbol: "arrow.uturn.backward", size: layout.auxiliarySize) { vm.retry() }
                            .disabled(!vm.canRetry)
                            .accessibilityLabel(language.text(vm.playsStroke ? .layoutRetryShot : .layoutRetry))
                            .accessibilityIdentifier("twoBall.retry")
                            .freeControlItem("shot.undo", key: vm.playsStroke ? .layoutRetryShot : .layoutRetry)
                        if vm.canReplayReference || vm.demonstrationInput != nil {
                            BTPracticeDemonstrationButton(enabled: vm.canReplayReference, size: layout.auxiliarySize,
                                identifier: "twoBall.referenceReplay", action: vm.replayReference)
                        } else {
                            BTGeometricReferenceButton(tool: vm.geometryReference,
                                enabled: vm.canAdjust && !vm.cameraTransitionBusy,
                                size: layout.auxiliarySize, identifier: "twoBall.geometry",
                                prepare: { vm.prepareGeometryReference() })
                                .freeControlItem("shot.replay", key: .layoutMeasure)
                        }
                    }
                }.frame(width: layout.columnWidth))
            },
            title: { Text(language.text(.sceneTwoBall)) }, leftContent: { _ in EmptyView() }, status: { EmptyView() })
    }

    private var sidebarInformation: some View {
        TwoBallSidebarLayout {
            sidebarMetric(language.text(.positionQuestion), value: (vm.record?.configuration.freePractice == true || !subscriptionManager.isPremium)
                ? "\(vm.record?.questionNumber ?? 1)" : "\(vm.record?.questionNumber ?? 1)/15",
                identifier: "twoBall.questionInfo", compact: false)
            sidebarMetric(language.text(.positionAverage), value: displayedAverage.map { String(format: "%.1f", $0) } ?? "—",
                          identifier: "twoBall.averageScore", compact: false)
            VStack(spacing: Spacing.xs) {
                VStack(spacing: 2) {
                    Text(language.positionCutAngle(vm.cutAngleDegrees.map { Int($0.rounded()) }))
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    ThicknessOverlapIcon(cutAngle: vm.cutAngleDegrees ?? 0)
                        .opacity(vm.cutAngleDegrees == nil ? 0.3 : 1).accessibilityHidden(true)
                }
                .font(.btCaption2).monospacedDigit().foregroundStyle(HUDStyle.valueMeasured)
                .accessibilityElement(children: .combine).accessibilityIdentifier("twoBall.cutAngle")
                if vm.mode == .trajectory, let question = vm.record?.current {
                    Text(language.text(.positionPathIndex)
                        .replacingOccurrences(of: "{index}", with: String(question.routeIndex + 1))
                        .replacingOccurrences(of: "{total}", with: String(question.routes.count)))
                        .font(.btCaption2).monospacedDigit().foregroundStyle(HUDStyle.valueMeasured)
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("twoBall.routeInfo")
                }
            }
            VStack(spacing: Spacing.xs) {
                if vm.mode == .trajectory {
                    routeLegend(language.text(.sceneTarget), color: Color(SeparationRouteStyle.target), dash: SeparationRouteStyle.legendDash)
                }
                if vm.shouldShowReference {
                    routeLegend(language.text(.positionReference), color: Color(SeparationRouteStyle.reference), dash: SeparationRouteStyle.legendDash)
                        .accessibilityIdentifier("twoBall.referenceLegend")
                        .accessibilityValue(language.text(.positionReferenceHint))
                }
                if vm.record?.latestShot != nil {
                    routeLegend(language.text(.positionActual), color: Color(vm.actualRoutePresentation.color(SeparationRouteStyle.actual)), dash: SeparationRouteStyle.legendDash)
                        .accessibilityIdentifier("twoBall.actualLegend")
                }
            }
            sidebarMetric(language.text(vm.mode == .trajectory ? .positionPathAverage : .positionQuestionAverage), value: vm.record?.currentRouteAverage(
                excluding: hidesPendingScore ? vm.record?.latestShot?.id : nil).map { String(format: "%.1f", $0) } ?? "—",
                identifier: "twoBall.routeAverageScore", compact: false,
                shortTitle: vm.mode == .free && language == .english ? language.text(.positionQuestionAvgShort) : nil)
            if vm.mode == .free, !hidesPendingScore, let detail = vm.record?.latestShot?.positionDetails(in: language) {
                BTScoreDetailsButton(detail: detail, identifier: "twoBall.latestScore") {
                    sidebarMetric(latestScoreTitle, value: latestValue, identifier: "twoBall.scoreValue",
                                  compact: false, showsInfo: true, shortTitle: shortScoreTitle)
                }
            } else {
                sidebarMetric(latestScoreTitle, value: latestValue, identifier: "twoBall.latestScore", compact: false)
            }
        }
    }

    private var latestValue: String {
        guard !hidesPendingScore, let shot = vm.record?.latestShot else { return "—" }
        if vm.mode == .trajectory { return String(format: "%.1f", shot.trajectoryScore) }
        return shot.freeScore.map { String(format: "%.1f", $0) } ?? "—"
    }

    private var hidesPendingScore: Bool { !vm.isReplaying && vm.phase == .playing }
    private var displayedAverage: Double? {
        guard !hidesPendingScore else { return nil }
        return vm.record?.averageScore
    }

    private func sidebarMetric(_ title: String, value: String, identifier: String, compact: Bool, showsInfo: Bool = false,
                               shortTitle: String? = nil) -> some View {
        VStack(spacing: compact ? 0 : 2) {
            HStack(spacing: 2) {
                Text(shortTitle ?? title).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(title)
                if showsInfo { Image(systemName: "info.circle").accessibilityHidden(true) }
            }.font(.btCaption2).foregroundStyle(HUDStyle.labelColor)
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
private struct TwoBallSidebarLayout: Layout {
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

private extension TwoBallShot {
    func positionDetails(in language: CueLanguage) -> String? {
        guard language != .simplified else { return scoreDetails }
        guard let total = freeScore else { return nil }
        let reason = failure.map { language.positionMessage($0) }
            ?? (continuationUnavailable == true ? language.text(.positionNextMiss) : nil)
        return language.positionScoreDetails(comfort, total: total, reason: reason)
    }
}

private extension CueLanguage {
    func twoBallPrompt(first: Int, second: Int, orientation: PocketDisplay.Orientation) -> String {
        text(.positionPairPrompt)
            .replacingOccurrences(of: "{first}", with: PocketDisplay.name(index: first, orientation: orientation, language: self))
            .replacingOccurrences(of: "{second}", with: PocketDisplay.name(index: second, orientation: orientation, language: self))
    }

    func twoBallResult(_ shot: TwoBallShot, mode: TwoBallMode, previous: Bool) -> String {
        if shot.failure == "第一球未进指定袋" || (mode == .free && shot.continuationUnavailable == true) {
            return text(.positionCannotPot)
        }
        let prefix = text(previous ? .positionPrevious : .positionCurrent)
        if let failure = shot.failure {
            return text(.positionShotFailure)
                .replacingOccurrences(of: "{shot}", with: prefix)
                .replacingOccurrences(of: "{reason}", with: positionMessage(failure))
        }
        if let score = mode == .trajectory ? shot.trajectoryScore : shot.freeScore {
            return text(.positionShotScore)
                .replacingOccurrences(of: "{shot}", with: prefix)
                .replacingOccurrences(of: "{score}", with: String(format: "%.1f", score))
        }
        if let difficulty = shot.difficulty {
            return text(.positionLegacyDifficulty)
                .replacingOccurrences(of: "{value}", with: String(format: "%.3f", difficulty.value))
        }
        return text(.positionNoPath).replacingOccurrences(of: "{shot}", with: prefix)
    }
}

// Shared only by the position-play exercises. These captions never enter a saved shot.
extension CueLanguage {
    func positionCutAngle(_ degrees: Int?) -> String {
        guard let degrees else { return text(.positionCutMissing) }
        return text(.positionCut).replacingOccurrences(of: "{angle}", with: String(degrees))
    }

    func positionScoreDetails(_ score: TwoBallComfortScore.Result?, total: Double, reason: String?,
                              direction: MiddlePocketDirectionScore.Result? = nil) -> String {
        if self == .simplified {
            return TwoBallComfortScore.details(score, total: total, reason: reason, direction: direction)
        }
        // The overlay uses the original key and ideographic space to detect,
        // separate and localize the total. Use saved components without recomputing.
        let visible = reason == nil ? score : nil
        func row(_ key: Key, _ number: Double?) -> String {
            text(key) + "　" + (number.map { String(format: "%.1f", $0) } ?? "—")
        }
        var rows = [row(.multiAngle, visible?.angle), row(.multiDistance, visible?.distance), row(.multiSpace, visible?.space)]
        if visible != nil, let direction {
            rows.append(text(.multiDirection) + "　×" + String(format: "%.2f", direction.coefficient))
        }
        rows.append(CueLanguage.simplified.text(.tableScore) + "　" + String(format: "%.1f", total))
        if let reason {
            rows += ["", text(.multiZeroScore).replacingOccurrences(of: "{reason}", with: reason)]
        } else if score == nil {
            rows += ["", text(.multiNoComponents)]
        }
        return rows.joined(separator: "\n")
    }

    /// Match complete, fixed application notices only. Preserve unrecognized values.
    func positionMessage(_ source: String) -> String {
        guard self != .simplified else { return source }
        switch source {
        case "0分，无法进指定袋，请重打": return text(.positionCannotPot)
        case "无法进指定袋": return text(.positionNoDirectRoute)
        case "目标球未进指定袋": return text(.positionObjectMiss)
        case "第一球未进指定袋": return text(.positionFirstMiss)
        case "未先碰第一球": return text(.positionWrongFirst)
        case "碰动第二球": return text(.positionSecondMoved)
        case "下一球无法直进指定袋": return text(.positionNextMiss)
        case "未能开始练习，请重试。": return text(.positionStartFailed)
        case "参考轨迹暂时无法生成，可重试或继续练习。": return text(.positionReferenceFailed)
        case "本杆未能完成，请重试。": return text(.positionShotFailed)
        case "本题的轨迹记录过大，请调整打点或力度后重试；尚未扣除题数。": return text(.positionRecordingLarge)
        case "未能保存本杆，请重试保存；尚未扣除题数。": return text(.positionSaveShotFailed)
        case "示范暂时无法播放，请重试。": return text(.positionDemoFailed)
        case "未能恢复本杆，请重试。": return text(.positionRestoreFailed)
        case "操作尚未保存，请重试。": return text(.positionActionUnsaved)
        case "暂时无法进入下一题，请重试。": return text(.positionNextFailed)
        case "练习尚未保存，请重试。": return text(.positionUnsaved)
        case "视图选择尚未保存，请重试。": return text(.positionViewUnsaved)
        case "账号已切换，请重新开始练习。": return text(.positionOwnerChanged)
        case "中杆参考不可用，可调整打点后击球": return text(.positionRefBlocked)
        case "中杆参考线路不可用": return text(.positionRefUnavailable)
        case "当前打点受库边或球遮挡，请调整打点后击球。": return text(.positionTipBlocked)
        case "当前线路无法进指定袋，请重打": return text(.positionRouteBlocked)
        case "请先碰库，再碰目标球": return text(.kickAimCushionFirst)
        case "母球落袋": return text(.multiScratch)
        case "暂时无法更新练习次数，请重试。": return text(.multiQuotaFailed)
        default: return source
        }
    }
}
