import SwiftUI
import SwiftData

struct AccuracyPracticeView: View {
    @Environment(\.cueLanguage) private var language
    @StateObject private var vm: AccuracyPracticeViewModel
    @ObservedObject private var tablePreferences = TablePreferencesStore.shared
    @ObservedObject private var owner = CurrentOwnerContext.shared
    @ObservedObject private var limiter = AngleUsageLimiter.accuracyTraining
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @State private var showSubscription = false
    @State private var pendingRestart = false
    @State private var pocketOrientation: PocketDisplay.Orientation = .landscape
    @StateObject private var questionNotices = BTRuleNoticeCenter()
    @StateObject private var resultNotices = BTRuleNoticeCenter()
    @StateObject private var operationNotices = BTRuleNoticeCenter()

    init(is3D: Bool) { _vm = StateObject(wrappedValue: AccuracyPracticeViewModel(is3D: is3D)) }
    var body: some View {
        practiceContent
        #if DEBUG
        .overlay(alignment: .topLeading) {
            if ProcessInfo.processInfo.arguments.contains("-trainingMerge.probe") {
                Color.clear.frame(width: 1, height: 1).accessibilityElement()
                    .accessibilityIdentifier("accuracy.mergeState").accessibilityValue(mergeState)
                    .allowsHitTesting(false)
            }
        }
        #endif
        .onAppear { vm.applicationActivityChanged(scenePhase == .active); vm.attach(context: context) }
        // The shared table suppresses scene callbacks during layout editing;
        // the timer must still observe background/foreground transitions.
        .onChange(of: scenePhase) { _, phase in vm.applicationActivityChanged(phase == .active) }
        .onReceive(subscriptionManager.$isPremium) { vm.limiter.isPremium = $0 }
        .onChange(of: owner.ownerKey) { _, _ in vm.ownerChanged() }
        .onChange(of: vm.temporaryTopDownActive) { _, active in if active { vm.markObservation("topDown") } }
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
        .sheet(isPresented: $showSubscription, onDismiss: {
            if pendingRestart && subscriptionManager.isPremium { vm.openSettings() }
            pendingRestart = false
        }) { SubscriptionView() }
        .alert(language.text(.positionPracticeAlert), isPresented: Binding(get: { vm.message != nil }, set: { if !$0 { vm.message = nil } })) {
            Button(language.text(.summaryDismiss)) { vm.message = nil }
        } message: { Text(language.shotPracticeMessage(vm.message ?? "")) }
    }
    private var practiceContent: some View {
        Group {
            switch vm.phase {
            case .loading:
                ProgressView(language.text(.positionLoading))
            case .settings:
                SceneTrainingSettings(route: vm.route, configuration: vm.record?.configuration ?? .init(),
                    restarting: vm.record != nil, showsSpinOptions: true,
                    recoveryIssue: vm.recoveryIssue, onRetryRecovery: vm.retryRecovery,
                    prepareBatch: AccuracyPreparedRound.prepare,
                    onStart: { vm.start($0, prepared: $1) },
                    onCancel: { if !vm.cancelSettings() { dismiss() } })
            default:
                tablePage.overlay {
                    if vm.phase == .summary {
                    Button { vm.reviewLastQuestion() } label: {
                        Color.black.opacity(0.45).ignoresSafeArea()
                    }.buttonStyle(.plain).accessibilityLabel(language.text(.positionReviewLast))
                        .accessibilityIdentifier("accuracy.reviewLast")
                    if let record = vm.record {
                        TrainingFinishContent(metrics: accuracyMetrics(record), onRestart: {
                            limiter.refreshDay()
                            if !subscriptionManager.isPremium && limiter.isLimitReached { pendingRestart = true; showSubscription = true }
                            else { vm.openSettings() }
                        }, onComplete: { dismiss() })
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("accuracy.summary")
                    }
                    }
                }
            }
        }
    }
    #if DEBUG
    private var mergeState: String {
        var values: [String: Any] = ["session": vm.record?.id.uuidString ?? "", "question": vm.record?.current?.id.uuidString ?? "",
            "phase": String(describing: vm.phase), "view": vm.is3D ? "3D" : "2D", "used": limiter.questionsUsedToday,
            "attempts": vm.record?.attempts.count ?? 0, "velocity": vm.velocity,
            "aimX": vm.record?.draftDirection.x ?? 0, "aimZ": vm.record?.draftDirection.z ?? 0,
            "spinX": vm.tip.x, "spinY": vm.tip.y, "pocket": vm.selectedPocketIndex]
        values["standardAnswer"] = vm.showsStandardAnswer
        values["outcome"] = vm.outcomeText
        values["ghostVisible"] = vm.scene.ghostBallNode?.isHidden == false
        values["answerAimVisible"] = vm.scene.strikeLineNode?.isHidden == false
        values["answerPocketVisible"] = vm.scene.pocketLineNode?.isHidden == false
        values["playerAimVisible"] = vm.scene.rootNode.childNode(withName: "accuracy.aimLine", recursively: false) != nil
        guard let data = try? JSONSerialization.data(withJSONObject: values, options: .sortedKeys) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }
    #endif
    private var questionPrompt: String {
        language.shotPrompt((vm.record?.cursor ?? 0) + 1, pocket: vm.selectedPocketIndex,
                            orientation: pocketOrientation, tip: vm.record?.current?.fixedTip ?? .center,
                            vertical: vm.allowsVerticalSpinEditing, side: vm.allowsSideSpinEditing)
    }
    private var resultNoticeID: String? {
        guard vm.phase == .result, let attempt = vm.record?.currentAttempt else { return nil }
        return attempt.id.uuidString
    }
    private var resultNoticeText: String {
        guard let question = vm.record?.current, let result = vm.displayedResult else { return "" }
        return language.accuracyOutcome(result.outcome, angle: Int(question.board.angle.rounded()))
    }
    private var information: [BTTeachingInformation] {
        var result: [BTTeachingInformation] = []
        if let notice = operationNotices.message {
            return [.init(text: language.shotPracticeMessage(notice.text), kind: .notice, symbol: "info.circle", identifier: "accuracy.notice")]
        }
        if questionNotices.message != nil {
            // Derive the label from the current orientation without restarting its timer.
            result.append(.init(text: questionPrompt, kind: .notice, identifier: "accuracy.question"))
        }
        if resultNotices.message != nil, vm.phase == .result {
            result.append(.init(text: resultNoticeText, kind: .readout, symbol: "info.circle", identifier: "accuracy.result"))
        }
        return result
    }
    private var controls: BTTablePlanningControls {
        .init(spinX: Binding(get: { Double(vm.tip.x) }, set: { vm.updateSpin($0, Double(vm.tip.y)) }),
            spinY: Binding(get: { Double(vm.tip.y) }, set: { vm.updateSpin(Double(vm.tip.x), $0) }),
            transparency: Binding(get: { tablePreferences.snapshot(for: vm.preferencePage)[.transparency] },
                set: { tablePreferences.apply(.transparency, value: $0, to: vm.preferencePage) }), instrumentsEnabled: vm.canAim, assessmentMode: true,
            allowsAssessmentAimCloseup: true,
            allowsAssessmentSpinEditing: vm.allowsVerticalSpinEditing || vm.allowsSideSpinEditing,
            allowsVerticalSpinEditing: vm.allowsVerticalSpinEditing,
            allowsSideSpinEditing: vm.allowsSideSpinEditing,
            isAnimating: vm.phase == .playing || vm.phase == .computing, allowsObservationWhileAnimating: vm.isTeachingShotRolling, paletteEnabled: false,
            allowsPocketSelection: false, primaryKind: vm.primaryKind,
            primaryEnabled: (vm.isReplaying || (vm.phase != .computing && vm.phase != .playing)) && !vm.cameraTransitionBusy,
            onPrimary: {
                if vm.isReplaying { vm.stopPlayback() }
                else if vm.phase == .saveFailed { vm.retrySave() }
                else if vm.phase == .result && vm.record?.currentAttempt?.result?.countsAsAttempt == true { vm.next() }
                else { vm.strike() }
            }, onPaletteTap: { _ in },
            menuItems: [
                .init(id: "accuracy.aimLine", group: .diagram, title: language.text(.settingsAimLine), selected: reviewLines.aim,
                    action: { setReviewLines(aim: !reviewLines.aim) }),
                .init(id: "accuracy.pocketLine", group: .diagram, title: language.text(.sceneObjectLine), selected: reviewLines.pocket,
                    action: { setReviewLines(pocket: !reviewLines.pocket) }),
                .init(id: "accuracy.trainingSettings", group: .practice, title: language.text(.templateSettings), disclosure: true, disabled: vm.isBusy, action: { vm.openSettings() }),
                .init(id: "accuracy.finish", group: .practice, title: language.text(.positionFinish), disabled: vm.isBusy, action: { vm.finish() })
            ], refreshTrajectory: {},
            applyPreferences: { preferences in
                vm.applyReviewPreferences(preferences)
                if preferences.enabled(.grid) { vm.markObservation("grid") }
                if preferences.enabled(.closeup) { vm.markObservation("closeup") }
            },
            onLayoutEditingChanged: { vm.layoutEditingChanged($0) },
            layoutEditingBlocked: vm.isBusy, onAimNudged: { vm.nudgeAim($0) },
            resolveP01AimPan: {
                guard vm.canPanToAim else { return nil }
                return { vm.nudgeAim($0) }
            },
            onObservation: { vm.markObservation($0) },
            closeupSnapshot: vm.canAim ? vm.closeupSnapshot : nil,
            onSpinChange: { vm.updateSpin($0, $1) }, paletteKeys: vm.record?.current.map { ["_\($0.ballNumber)"] } ?? [], maximumPaletteCount: 1)
    }
    private var reviewLines: AccuracyReviewLines {
        tablePreferences.snapshot(for: vm.preferencePage).accuracyReviewLines ?? .init()
    }
    private func setReviewLines(aim: Bool? = nil, pocket: Bool? = nil) {
        var lines = reviewLines
        if let aim { lines.aim = aim }
        if let pocket { lines.pocket = pocket }
        tablePreferences.setAccuracyReviewLines(lines, for: vm.preferencePage)
    }
    private var tablePage: some View {
        BTTeachingTablePage(vm: vm, titleLabel: TrainingProject.accuracy.displayTitle(language: language), identifier: "accuracy", preferencePage: vm.preferencePage,
            onTrainingViewChange: { vm.switchTrainingView(to: $0) }, velocity: Binding(get: { vm.velocity }, set: { vm.velocity = $0 }),
            planning: controls, information: information, usesStandardTitle: true, fitsLongTitle: true,
            onPocketOrientationChange: { pocketOrientation = $0 },
            pairedLeftContent: { layout in
                AnyView(VStack(spacing: layout.groupSpacing) {
                    VStack(spacing: 0) {
                        Text(language.text(.positionQuestion)).foregroundStyle(HUDStyle.labelColor)
                        Text((vm.record?.configuration.freePractice == true || !subscriptionManager.isPremium)
                             ? "\((vm.record?.cursor ?? 0) + 1)" : "\((vm.record?.cursor ?? 0) + 1)/15")
                        Text(language.text(.accuracyRateShort)).foregroundStyle(HUDStyle.labelColor)
                            .accessibilityLabel(language.text(.practicePocketRate))
                        Text(vm.potRate)
                    }.font(.btCaption2).monospacedDigit().foregroundStyle(.white)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .frame(height: layout.topDiameter + 14)
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("accuracy.questionInfo")
                    BTTeachingAimRuler(layout: layout, enabled: vm.canAim, onNudge: { vm.nudgeAim($0) },
                        degreesPerPoint: AimWheelGain.degreesPerPoint(distanceMeters: cueDistance))
                        .accessibilityIdentifier("accuracy.aimWheel")
                    let actions = layout.horizontalActions
                        ? AnyLayout(HStackLayout(spacing: layout.groupSpacing))
                        : AnyLayout(VStackLayout(spacing: layout.groupSpacing))
                    actions {
                        BTHUDCompactAction(title: language.text(.tableRetryShort), symbol: "arrow.uturn.backward", size: layout.auxiliarySize) { vm.retry() }
                            .disabled(!vm.canRetry)
                            .accessibilityIdentifier("accuracy.retry")
                            .freeControlItem("shot.undo", key: .layoutRetryShot)
                        BTHUDCompactAction(title: language.text(.layoutReplay), symbol: "play.rectangle", size: layout.auxiliarySize) { vm.replayLastShot() }
                            .disabled(!vm.canPlayback)
                            .accessibilityIdentifier("accuracy.playback")
                            .freeControlItem("shot.replay", key: .layoutReplay)
                    }
                }.frame(width: layout.columnWidth))
            },
            title: { Text(TrainingProject.accuracy.displayTitle(language: language)) }, leftContent: { _ in EmptyView() }, status: { EmptyView() })
    }
    private var cueDistance: Float {
        guard let board = vm.record?.current?.board else { return 1 }
        return hypot(board.cue.x - board.target.x, board.cue.z - board.target.z)
    }
}

func accuracyMetrics(_ record: AccuracyPracticeRecord) -> [(String, String)] {
    [("题数", "\(record.validAttempts.count)"), ("进球数量", "\(record.successCount)"),
     ("进球率", SceneTrainingMetrics.percentage(record.successCount, of: record.validAttempts.count))]
}

struct AccuracyPracticeSummary: View {
    let record: AccuracyPracticeRecord
    var body: some View {
        TrainingFinishContent(metrics: accuracyMetrics(record), onRestart: nil, onComplete: nil)
    }
}

extension CueLanguage {
    // Group the format and pocket name so broken translations cannot mix directions or languages.
    func shotPrompt(_ index: Int, pocket: Int, orientation: PocketDisplay.Orientation,
                    tip: AccuracyTip? = nil, vertical: Bool = false, side: Bool = false) -> String {
        var keys: [Key] = [.practicePrompt, .scenePocketTopLeft, .scenePocketTopRight, .scenePocketBottomLeft,
                           .scenePocketBottomRight, .scenePocketTop, .scenePocketBottom, .scenePocketLeft, .scenePocketRight]
        if let tip {
            if vertical && side { keys.append(.accuracyTipFree) }
            else if vertical { keys += [.accuracyTipHeight, tip.x == 0 ? .accuracyNoSide : .accuracyFixed] }
            else if side { keys += [.accuracyTipSide, tip.y == 0 ? .accuracyCenterHeight : .accuracyFixed] }
            else { keys += [tip.category.displayKey, tip.raisedForClearance ? .accuracyClearance : .accuracyAssigned] }
        } else { keys.append(.separationAdjust) }
        #if DEBUG
        let language = presentationLanguage(requiring: keys)
        #else
        let language = CueLanguage.simplified
        #endif
        let action = tip.map { language.accuracyInstruction($0, vertical: vertical, side: side) } ?? language.text(.separationAdjust)
        return language.countText(.practicePrompt, index)
            .replacingOccurrences(of: "{action}", with: action)
            .replacingOccurrences(of: "{pocket}", with: PocketDisplay.name(index: pocket, orientation: orientation, language: language))
    }

    private func accuracyInstruction(_ tip: AccuracyTip, vertical: Bool, side: Bool) -> String {
        if vertical && side { return text(.accuracyTipFree) }
        if vertical || side {
            let component = vertical ? tip.x : tip.y
            let fixed: String
            if component == 0 {
                fixed = text(vertical ? .accuracyNoSide : .accuracyCenterHeight)
            } else {
                let reading = SpinDisplay.readout(spinX: vertical ? Double(component) : 0,
                                                  spinY: side ? Double(component) : 0, words: tipWords)
                fixed = text(.accuracyFixed).replacingOccurrences(of: "{tip}", with: reading)
            }
            return text(vertical ? .accuracyTipHeight : .accuracyTipSide).replacingOccurrences(of: "{fixed}", with: fixed)
        }
        return text(tip.raisedForClearance ? .accuracyClearance : .accuracyAssigned)
            .replacingOccurrences(of: "{tip}", with: text(tip.category.displayKey))
    }

    func accuracyOutcome(_ outcome: AccuracyShotJudgement.Outcome, angle: Int) -> String {
        switch outcome {
        case .success: text(.accuracySuccess).replacingOccurrences(of: "{angle}", with: String(angle))
        case .missed: text(.bankMissed)
        case .wrongPocket: text(.accuracyWrongPocket)
        case .scratch: text(.multiScratch)
        case .indirect: text(.accuracyDirect)
        case .technicalFailure: text(.accuracyNoResult)
        }
    }

    func shotPracticeMessage(_ source: String) -> String {
        guard self != .simplified else { return source }
        switch source {
        case "视角未能保存，请重试。": return text(.positionViewUnsaved)
        case "练习未能保存，请重试结束。": return text(.practiceFinishUnsaved)
        case "今日题量已用完，可查看已完成的练习。": return text(.accuracyLimit)
        case "今日题量已用完，请查看本轮总结。": return text(.accuracyLimitSummary)
        case "当前方向受库边或球遮挡，请调整瞄准方向。": return text(.accuracyAimBlocked)
        case "本次击球未能保存，请重试。": return text(.accuracyShotUnsaved)
        case "本杆计算未完成，可重试同一杆。": return text(.accuracyIncomplete)
        case "练习暂时无法读取，请重试。": return text(.accuracyReadFailed)
        case "参考轨迹暂时无法生成，请重试。": return text(.separationReferenceFailed)
        case "本次击球未能完成，请重试。": return text(.positionShotFailed)
        case "示范暂时无法完成，请重试。": return text(.separationDemoFailed)
        default: return positionMessage(source)
        }
    }
}
