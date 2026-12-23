import SwiftUI
import SwiftData
import SceneKit

struct DefensePracticeView: View {
    @Environment(\.cueLanguage) private var language
    @State private var pocketOrientation: PocketDisplay.Orientation = .landscape
    @StateObject private var vm: DefensePracticeViewModel
    @ObservedObject private var tablePreferences = TablePreferencesStore.shared
    @ObservedObject private var owner = CurrentOwnerContext.shared
    @ObservedObject private var limiter = AngleUsageLimiter.defenseTraining
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var subscriptionManager: SubscriptionManager

    @StateObject private var questionNotices = BTRuleNoticeCenter()
    @StateObject private var resultNotices = BTRuleNoticeCenter()
    @State private var choosingDemonstration = false
    @StateObject private var operationNotices = BTRuleNoticeCenter()

    init(is3D: Bool) { _vm = StateObject(wrappedValue: DefensePracticeViewModel(is3D: is3D)) }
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
                DefensePracticeSettings(configuration: vm.record?.configuration ?? .init(), restarting: vm.record != nil,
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
                        .accessibilityIdentifier("defense.reviewLast")
                    if let record = vm.record {
                        TrainingFinishContent(metrics: record.finishMetrics,
                            onRestart: { vm.restart() }, onComplete: { dismiss() })
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("defense.summary")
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
                                  localize: language.defenseMessage)
        }
        .onDisappear { questionNotices.clear(); resultNotices.clear(); operationNotices.clear() }
        .overlay(alignment: .topLeading) {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-defense.probe") {
                Color.clear.frame(width: 1, height: 1).accessibilityElement()
                    .accessibilityLabel("防守练习测试状态").accessibilityValue(vm.diagnostic)
                    .accessibilityIdentifier("defense.probe").allowsHitTesting(false)
            }
            #endif
        }
        .sheet(isPresented: $vm.needsSubscription, onDismiss: { vm.subscriptionDismissed() }) { SubscriptionView() }
        .alert(language.text(.positionPracticeAlert), isPresented: Binding(get: { vm.message != nil }, set: { if !$0 { vm.message = nil } })) {
            Button(language.text(.summaryDismiss)) { vm.message = nil }
        } message: { Text(language.defenseMessage(vm.message ?? "")) }
    }
    private var questionPrompt: String {
        guard let q = vm.record?.current else { return "" }
        return language.defensePrompt(own: q.ballNumber, other: q.source.opponentBallNumber)
    }
    private var resultNoticeID: String? {
        guard (vm.phase == .result || vm.phase == .aiming || vm.phase == .saveFailed),
              let shot = vm.record?.latestShot else { return nil }
        return "\(shot.id.uuidString):\(vm.record?.showingResult == true)"
    }
    private var resultNoticeText: String {
        guard let shot = vm.record?.latestShot else { return "" }
        return language.defenseResult(shot.effect, previous: vm.record?.showingResult == false)
    }
    private var information: [BTTeachingInformation] {
        var result: [BTTeachingInformation] = []
        if let notice = operationNotices.message {
            return [.init(text: language.defenseMessage(notice.text), kind: .notice, symbol: "info.circle", identifier: "defense.notice")]
        }
        if questionNotices.message != nil {
            result.append(.init(text: questionPrompt, kind: .notice, symbol: "info.circle", identifier: "defense.question"))
        }
        if !hidesPendingScore, resultNotices.message != nil {
            result.append(.init(text: resultNoticeText, kind: .readout, symbol: "info.circle", identifier: "defense.result"))
        }
        return result
    }
    private var controls: BTTablePlanningControls {
        .init(spinX: Binding(get: { Double(vm.instrumentInput.spinX) }, set: { vm.setSpin($0, Double(vm.input.spinY)) }),
            spinY: Binding(get: { Double(vm.instrumentInput.spinY) }, set: { vm.setSpin(Double(vm.input.spinX), $0) }),
            transparency: Binding(get: { tablePreferences.snapshot(for: vm.preferencePage)[.transparency] },
                set: { tablePreferences.apply(.transparency, value: $0, to: vm.preferencePage) }),
            velocityRange: ShotTuning.velocityRange, instrumentsEnabled: vm.canAdjust, showsReadOnlyDemonstration: vm.demonstrationInput != nil,
            assessmentMode: true, allowsAssessmentAimCloseup: true, allowsAssessmentSpinEditing: true,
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
                .init(id: "defense.trainingSettings", group: .practice, title: language.text(.templateSettings), disclosure: true, disabled: vm.isBusy,
                      action: { vm.openSettings() })
            ] + (vm.canReplayReference && (vm.record?.current?.source.references.count ?? 0) > 1 ? [
                .init(id: "defense.moreRoutes", group: .practice, title: language.text(.defenseMore), disclosure: true,
                      action: { choosingDemonstration = true })
            ] : []), refreshTrajectory: {}, onLayoutEditingChanged: vm.layoutEditingChanged,
            layoutEditingBlocked: !vm.canAdjust, onAimNudged: { vm.nudgeAim($0) },
            resolveP01AimPan: {
                guard vm.canPanToAim else { return nil }
                return { vm.nudgeAim($0) }
            },
            closeupSnapshot: vm.canAdjust ? vm.closeupSnapshot : nil,
            onSpinChange: { vm.setSpin($0, $1) },
            paletteKeys: vm.record?.current?.source.keys ?? [], maximumPaletteCount: 3, paletteRoles: vm.paletteRoles,
            showsPaletteRoleNumbers: false, paletteRoleDescription: { key in
                guard let q = vm.record?.current else { return nil }
                if q.source.ownBallNumber == q.source.opponentBallNumber { return language.text(.defenseSharedBall) }
                if key == "_\(q.source.ownBallNumber)" { return language.text(.defenseOwnBall) }
                return key == "_\(q.source.opponentBallNumber)" ? language.text(.defenseOpponentBall) : language.text(.tableNumberedBall).replacingOccurrences(of: "{number}", with: "8")
            })

    }
    private var tablePage: some View {
        BTTeachingTablePage(vm: vm, titleLabel: language.text(.sceneDefense), identifier: "defense", preferencePage: vm.preferencePage,
            insufficientSpaceMessage: language.text(.defenseWindow),
            onTrainingViewChange: { vm.switchTrainingView(to: $0) }, velocity: Binding(get: { Double(vm.instrumentInput.velocity) }, set: { vm.velocity = $0 }),
            planning: controls, information: information, avoidsNoticeBallOverlap: true,
            usesStandardTitle: true, fitsLongTitle: true, showsPalette: true,
            onPocketOrientationChange: { pocketOrientation = $0 },
            pairedLeftContent: { layout in
                AnyView(VStack(spacing: layout.groupSpacing) {
                    VStack(spacing: 0) {
                        Text(language.text(.positionQuestion)).foregroundStyle(HUDStyle.labelColor)
                        Text((vm.record?.configuration.freePractice == true || !subscriptionManager.isPremium)
                            ? "\(vm.record?.questionNumber ?? 1)" : "\(vm.record?.questionNumber ?? 1)/15")
                        Text(language.text(.defenseAvg)).foregroundStyle(HUDStyle.labelColor)
                            .accessibilityLabel(language.text(.practiceSafetyAverage))
                        Text(hidesPendingScore ? "—" : vm.record?.average ?? "—")
                    }.font(.btCaption2).monospacedDigit().foregroundStyle(.white)
                        .lineLimit(1).minimumScaleFactor(0.8)
                        .frame(height: layout.topDiameter + 14)
                        .accessibilityElement(children: .combine).accessibilityIdentifier("defense.questionInfo")
                    if vm.phase == .result || vm.phase == .summary {
                        VStack(spacing: layout.groupSpacing) {
                            ScrollView(.vertical) {
                                VStack(spacing: layout.groupSpacing) {
                                    scoreRow(.defenseSafety, value: vm.record?.latestShot.map { language.defenseScore($0.effect) } ?? "—",
                                             label: .defenseSafetyAX)
                                        .accessibilityHint(language.defenseMessage(vm.record?.latestShot?.effect.unavailableReason ?? ""))
                                    if vm.record?.configuration.mode == .trajectory {
                                        scoreRow(.defensePath, value: vm.record?.latestShot?.trajectoryScore.map { String(format: "%.1f", $0) } ?? "—",
                                                 label: .defensePathAX)
                                        routeLegends
                                    }
                                }.frame(maxWidth: .infinity)
                            }
                            .scrollIndicators(.hidden)
                            .frame(minHeight: 0, maxHeight: .infinity)
                        }.font(.btCaption2).monospacedDigit().frame(maxHeight: .infinity)
                            .accessibilityElement(children: .contain).accessibilityIdentifier("defense.scores")
                    } else {
                        BTTeachingAimRuler(layout: layout, enabled: vm.canAdjust, onNudge: { vm.nudgeAim($0) },
                            degreesPerPoint: AimWheelGain.degreesPerPoint(distanceMeters: cueDistance))
                            .accessibilityIdentifier("defense.aimWheel")
                    }
                    let actions = layout.horizontalActions
                        ? AnyLayout(HStackLayout(spacing: layout.groupSpacing))
                        : AnyLayout(VStackLayout(spacing: layout.groupSpacing))
                    actions {
                        BTHUDCompactAction(title: language.text(vm.playsStroke ? .tableRetryShort : .positionRetryShort), symbol: "arrow.uturn.backward", size: layout.auxiliarySize) { vm.retry() }
                            .disabled(!vm.canRetry)
                            .accessibilityIdentifier("defense.retry")
                            .freeControlItem("shot.undo", key: vm.playsStroke ? .layoutRetryShot : .layoutRetry)
                        if vm.canReplayReference || vm.demonstrationInput != nil {
                            BTPracticeDemonstrationButton(enabled: vm.canReplayReference, size: layout.auxiliarySize,
                                identifier: "defense.referenceReplay", action: vm.replayReference)
                                .accessibilityHint(language.text((vm.record?.current?.source.references.count ?? 0) > 1 ? .defenseReferenceHint : .defenseSingleHint))
                                .confirmationDialog(language.text(.defenseChoose), isPresented: $choosingDemonstration, titleVisibility: .visible) {
                                    if let question = vm.record?.current {
                                        ForEach(question.source.references.indices, id: \.self) { i in
                                            Button(language.defenseDemo(question, at: i, orientation: pocketOrientation)) { vm.replayReference(at: i) }
                                        }
                                    }
                                    Button(language.text(.layoutCancel), role: .cancel) {}
                                }
                        } else if vm.phase == .result, vm.record?.configuration.mode == .free {
                            BTHUDCompactAction(title: language.text(.layoutReplay), symbol: "play.fill", size: layout.auxiliarySize) { vm.replayLastShot() }
                                .disabled(!vm.canPlayback).accessibilityIdentifier("defense.replay")
                                .freeControlItem("shot.replay", key: .layoutReplay)
                        } else {
                            BTGeometricReferenceButton(tool: vm.geometryReference, enabled: vm.canAdjust && !vm.cameraTransitionBusy,
                                size: layout.auxiliarySize, identifier: "defense.geometry", prepare: { vm.prepareGeometryReference() })
                                .freeControlItem("shot.replay", key: .layoutMeasure)
                        }
                    }
                }.frame(width: layout.columnWidth))
            },
            title: { Text(language.text(.sceneDefense)) }, leftContent: { _ in EmptyView() }, status: { EmptyView() })
            .task(id: vm.record?.current?.id) {
                // Start the notice lifetime after the table mounts, not during settings/loading.
                await Task.yield()
                guard !Task.isCancelled, vm.phase == .aiming, vm.record?.current != nil else { return }
                questionNotices.show(questionPrompt, tone: .info, priority: .selection)
            }
            .onDisappear { questionNotices.clear() }
    }

    private func scoreRow(_ key: CueLanguage.Key, value: String, label: CueLanguage.Key) -> some View {
        let name = Text(language.text(key)).foregroundStyle(HUDStyle.labelColor)
        let score = Text(value).foregroundStyle(.white)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.xs) { name; score }.fixedSize()
            VStack(spacing: 2) { name; score }.multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(language.text(label).replacingOccurrences(of: "{score}", with: value))
    }

    private func routeSample(_ color: UIColor) -> some View {
        Path { path in path.move(to: .init(x: 0, y: 1)); path.addLine(to: .init(x: 14, y: 1)) }
            .stroke(Color(color), style: StrokeStyle(lineWidth: 1.5, dash: SeparationRouteStyle.legendDash))
            .frame(width: 14, height: 2).accessibilityHidden(true)
    }
    private func routeLegend(_ key: String, target: Bool) -> some View {
        let cue = key == ShotInput.cueBallName
        let number = cue ? "" : String(PositionPlayBall.number(for: key) ?? 0)
        let short: CueLanguage.Key = cue ? (target ? .defenseRefCue : .defenseShotCue) : (target ? .defenseRefBall : .defenseShotBall)
        let full: CueLanguage.Key = cue ? (target ? .defenseRefCueAX : .defenseShotCueAX) : (target ? .defenseRefBallAX : .defenseShotBallAX)
        let color = target ? DefenseRouteStyle.target(for: key)
            : cue ? TrajectoryStyle.aimColor : TrajectoryStyle.potColor(for: key)
        let sample = routeSample(target ? color : vm.actualRoutePresentation.color(color))
        let name = Text(language.text(short).replacingOccurrences(of: "{number}", with: number))
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: Spacing.xs) { sample; name }.fixedSize()
            VStack(spacing: 2) {
                sample
                name.multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(language.text(full).replacingOccurrences(of: "{number}", with: number))
    }
    private var routeLegends: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(vm.referenceRouteKeys, id: \.self) { routeLegend($0, target: true) }
            }.accessibilityIdentifier("defense.targetLegend")
            VStack(alignment: .leading, spacing: 2) {
                ForEach(vm.actualRouteKeys, id: \.self) { routeLegend($0, target: false) }
            }.accessibilityIdentifier("defense.actualLegend")
        }.font(.btCaption2).foregroundStyle(.white)
    }

    private var hidesPendingScore: Bool { !vm.isReplaying && vm.phase == .playing }
    private var cueDistance: Float {
        guard let board = vm.record?.current?.board else { return 1 }
        return hypot(board.cue.x-board.target.x, board.cue.z-board.target.z)
    }
}

// Keep the archived shot, error strings and attribution intact. Only map known app text.
extension CueLanguage {
    private func defenseLanguage(_ keys: [Key]) -> CueLanguage {
        #if DEBUG
        return presentationLanguage(requiring: keys)
        #else
        return .simplified
        #endif
    }

    func defensePrompt(own: Int, other: Int) -> String {
        text(.defensePrompt)
            .replacingOccurrences(of: "{own}", with: String(own))
            .replacingOccurrences(of: "{other}", with: String(other))
    }

    private func defenseReason(_ raw: String) -> Key? {
        switch raw {
        case "母球落袋": .multiScratch
        case "8号球进袋，本次防守结束": .defenseEightDown
        case "我方球进袋，未完成纯防守任务": .defenseOwnDown
        case "未先碰我方目标球": .defenseWrongFirst
        case "碰球后没有球碰库或进袋": .defenseNoRail
        case "未找到可靠的进袋路线；不计均分": .defenseNoRoute
        case "评估信息不足；不计均分": .defenseInsufficient
        default: nil
        }
    }

    func defenseMessage(_ raw: String) -> String {
        switch raw {
        case "本杆轨迹暂时无法显示，请重试。": return text(.defensePathFailed)
        case "本题参考杆缺少击球方向": return text(.defenseMissingAim)
        default:
            if let key = defenseReason(raw) { return text(key) }
            return positionMessage(raw)
        }
    }

    func defenseScore(_ effect: DefenseEffect) -> String {
        effect.score == nil ? text(.defenseNoScore) : effect.scoreText
    }

    func defenseResult(_ effect: DefenseEffect, previous: Bool) -> String {
        let shot: Key = previous ? .positionPrevious : .positionCurrent
        let base = [shot, Key.defenseResult]
        let language: CueLanguage
        let result: String
        if let failure = effect.failure {
            if let key = defenseReason(failure) {
                language = defenseLanguage(base + [key])
                result = language.text(key)
            } else {
                language = .simplified
                result = failure
            }
        } else if effect.score != nil {
            language = defenseLanguage(base + [.defenseScored])
            result = language.text(.defenseScored).replacingOccurrences(of: "{score}", with: effect.scoreText)
        } else {
            let reason = effect.unavailableReason ?? CueLanguage.simplified.text(.defenseInsufficient)
            if let key = defenseReason(reason) {
                language = defenseLanguage(base + [.defenseUnscored, key])
                result = language.text(.defenseUnscored).replacingOccurrences(of: "{reason}", with: language.text(key))
            } else {
                language = .simplified
                result = effect.resultText
            }
        }
        return language.text(.defenseResult)
            .replacingOccurrences(of: "{shot}", with: language.text(shot))
            .replacingOccurrences(of: "{result}", with: result)
    }

    // Same fixed 2D orientation as PocketDisplay and BankRailDisplay, including during 3D playback.
    func defenseDemo(_ question: DefenseQuestion, at index: Int, orientation: PocketDisplay.Orientation) -> String {
        let rails: [Key] = orientation == .landscape
            ? [.defenseBottomLeft, .defenseBottomRight, .defenseTopLeft, .defenseTopRight, .defenseLeft, .defenseRight]
            : [.defenseRightLow, .defenseRightHigh, .defenseLeftLow, .defenseLeftHigh, .defenseBottom, .defenseTop]
        let events = question.source.references[index].expected.events
        func sequence(_ number: Int) -> [Key] {
            let hits = events.filter { $0.kind == "cushion" && $0.ballNumbers == [number] }
                .compactMap(\.railIndex).compactMap { rails.indices.contains($0) ? rails[$0] : nil }
            return hits.isEmpty ? [.defenseNoRailHit] : hits
        }
        let cue = sequence(0), object = sequence(question.ballNumber)
        let title: Key = index == question.referenceIndex ? .defenseRef : .defenseRoute
        let language = defenseLanguage([.defenseDemo, title] + cue + object)
        return language.text(.defenseDemo)
            .replacingOccurrences(of: "{route}", with: language.countText(title, index + 1))
            .replacingOccurrences(of: "{cue}", with: cue.map { language.text($0) }.joined(separator: "→"))
            .replacingOccurrences(of: "{number}", with: String(question.ballNumber))
            .replacingOccurrences(of: "{object}", with: object.map { language.text($0) }.joined(separator: "→"))
    }
}
