import SwiftUI
import SwiftData

struct SpatialQuizView: View {
    @Environment(\.cueLanguage) private var language
    @StateObject private var vm: SpatialQuizViewModel
    @ObservedObject private var owner=CurrentOwnerContext.shared
    @ObservedObject private var preferences=TablePreferencesStore.shared
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var subscription: SubscriptionManager
    @StateObject private var notices=BTRuleNoticeCenter()
    @State private var detail:String?
    init(mode:SpatialQuizMode) { _vm=StateObject(wrappedValue:SpatialQuizViewModel(mode:mode)) }
    var body: some View {
        Group {
            if vm.loading { ProgressView(language.text(.positionLoading)) }
            else if vm.showsSettings {
                SpatialQuizSettings(vm:vm) { if !vm.cancelSettings() { dismiss() } }.id(owner.ownerKey)
            } else {
                ProAccessGate(requiresPremium:!vm.busy && vm.record?.configuration.freePractice == true &&
                    vm.record?.currentFirst == nil && vm.record?.pending == nil) {
                    table.overlay {
                        if vm.record?.phase == .summary,let record=vm.record {
                            Button(action:vm.reviewLast) { Color.black.opacity(0.45).ignoresSafeArea() }.buttonStyle(.plain).accessibilityLabel(language.text(.positionReviewLast))
                            TrainingFinishContent(metrics:[(language.text(.practiceAnswered),"\(record.totalCount)"),(language.text(.historySuccessRate),record.successRate)],
                                onRestart:{vm.openSettings()},onComplete:{dismiss()})
                                .accessibilityIdentifier(vm.identifier+".summary")
                        }
                    }
                }
            }
        }
        .overlay {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-spatialQuiz.probe") {
                Color.clear.frame(width:1,height:1).accessibilityElement()
                    .accessibilityLabel("空间练习测试状态").accessibilityValue(vm.diagnostic)
                    .accessibilityIdentifier(vm.identifier+".probe").allowsHitTesting(false)
            }
            #endif
        }
        .onAppear { vm.limiter.isPremium=subscription.isPremium;vm.attach(context:context) }
        .onChange(of:subscription.isPremium) { _,value in vm.limiter.isPremium=value }
        .onChange(of:owner.ownerKey) { _,_ in vm.ownerChanged() }
        .onChange(of:vm.record?.latestShot?.id) { _,_ in showResult() }
        .onChange(of:vm.session?.activity) { _,_ in if !vm.busy { showResult() } }
        .sheet(isPresented:$vm.needsSubscription) { SubscriptionView() }
        .alert(language.text(.positionPracticeAlert),isPresented:Binding(get:{vm.message != nil},set:{if !$0 {vm.message=nil}})) {
            Button(language.text(.summaryDismiss)) {vm.message=nil}
        } message: { Text(language.spatialQuizMessage(vm.message ?? "")) }
        .onDisappear { notices.clear() }
    }
    private func showResult() {
        guard !vm.busy,let shot=vm.record?.latestShot else { return }
        notices.show(shot.outcome.text, tone: .info, priority: .ruling,
                     localize: language.spatialQuizMessage)
    }
    private var historyMenu:[DailyHUDMenuItem] {
        [
            .init(id:vm.identifier+".route",title:language.text(.spatialRoute),selected:vm.showsLastRoute,action:vm.toggleLastRoute),
            .init(id:vm.identifier+".details",title:language.text(.spatialDetails),action:{ detail=shotDetails }),
            .init(id:vm.identifier+".normal",title:language.text(.spatialNormal),selected:vm.playbackSpeed==1,action:{vm.playbackSpeed=1}),
            .init(id:vm.identifier+".slow",title:language.text(.spatialSlow),selected:vm.playbackSpeed==0.25,action:{vm.playbackSpeed=0.25}),
            .init(id:vm.identifier+".playerReplay",title:language.text(.spatialPlayerReplay),disabled:!vm.canReplay,action:vm.replay)
        ]
    }
    private var shotDetails:String {
        guard let shot=vm.record?.latestShot else { return language.text(.spatialNoShot) }
        let input=shot.physical.input
        return [
            language.spatialQuizMessage(shot.outcome.text),
            language.text(.spatialSpeed).replacingOccurrences(of: "{value}", with: String(format:"%.2f",input.speed)),
            language.text(.spatialElevation).replacingOccurrences(of: "{value}", with: String(format:"%.2f",input.elevation)),
            language.text(.spatialTipX)
                .replacingOccurrences(of: "{x}", with: String(format:"%.2f",input.spinX)),
            language.text(.spatialTipY)
                .replacingOccurrences(of: "{y}", with: String(format:"%.2f",input.spinY)),
            language.text(.spatialHeight).replacingOccurrences(of: "{value}", with: String(format:"%.1f",shot.physical.maximumHeight*100))
        ].joined(separator:"\n")
    }
    private var controls:BTTablePlanningControls {
        var value = BTTablePlanningControls(
            spinX:Binding(get:{vm.displayedInput.spinX},set:{vm.setSpin($0,vm.input.spinY)}),
            spinY:Binding(get:{vm.displayedInput.spinY},set:{vm.setSpin(vm.input.spinX,$0)}),
            transparency:Binding(get:{preferences.snapshot(for:vm.preferencePage)[.transparency]},set:{preferences.apply(.transparency,value:$0,to:vm.preferencePage)}),
            instrumentsEnabled:vm.canAdjust,isAnimating:vm.busy,paletteEnabled:false,
            primaryKind: vm.primaryKind,primaryEnabled:vm.primaryEnabled,
            onPrimary:{vm.primary()},onPaletteTap:{_ in},menuItems:[],refreshTrajectory:{vm.refreshAim()})
        value.velocityRange=0.1...8
        value.showsReadOnlyDemonstration=vm.session?.activity == .demonstrating
        value.assessmentMode=true;value.allowsAssessmentAimCloseup=true;value.allowsAssessmentSpinEditing=true
        value.closeupSnapshot=vm.canAdjust ? vm.closeupSnapshot : nil
        value.defersStrikeAccessUntilSubmission=false;value.locksSceneInteraction=vm.busy
        value.allowsObservationWhileAnimating=vm.isTeachingShotRolling
        value.showsPlacementHint=false;value.allowsPocketSelection=false
        value.menuItems=[
            .init(id:vm.identifier+".settings",group:.practice,title:language.text(.templateSettings),disclosure:true,disabled:vm.busy,action:{vm.openSettings()}),
            .init(id:vm.identifier+".finish",group:.practice,title:language.text(.positionFinish),disabled:vm.busy,action:{vm.finish()})]
        value.onLayoutEditingChanged={vm.layoutEditingChanged($0)};value.layoutEditingBlocked=vm.busy
        value.onAimNudged={vm.nudgeAim($0)}
        value.resolveP01AimPan=nil // Scene drags observe; only the direction ruler changes aim.
        value.showsAimCloseupSetting=true;value.showsTrajectorySetting=false;value.showsSeparationSetting=false
        value.onSpinChange={vm.setSpin($0,$1)};value.paletteKeys=vm.paletteKeys;value.maximumPaletteCount=2
        value.paletteRoleDescription={ [language] key in language.text(key == "_8" ? .spatialObstacle : .tableObjectBall) }
        value.secondaryMenu = .init(id:vm.identifier+".lastShot",title:language.text(.layoutPreviousShot),disabled:vm.busy || vm.record?.latestShot == nil,items:historyMenu)
        return value
    }
    private var information:[BTTeachingInformation] {
        if let notice=notices.message { return [.init(text:language.spatialQuizMessage(notice.text),kind:.notice,symbol:"info.circle",identifier:vm.identifier+".result")] }
        if vm.canAdjust && !vm.cueAccessible { return [.init(text:language.text(.spatialBlocked),kind:.notice,symbol:"info.circle",identifier:vm.identifier+".blocked")] }
        return []
    }
    private var title: String { language.text(vm.mode == .masse ? .sceneMasse : .sceneJump) }

    private var settledResultKeys: [String] {
        guard notices.message != nil, vm.record?.phase == .result, vm.session?.activity == .idle else { return [] }
        // The palette lists object balls only. The cue ball may stop just behind the result icon.
        return [PositionPlayBall.cueKey] + vm.onTableKeys
    }

    private var table:some View {
        BTTeachingTablePage(vm:vm,titleLabel:title,identifier:vm.identifier,preferencePage:vm.preferencePage,
            fixedView3D:true,velocity:Binding(get:{vm.displayedInput.speed},set:{value in vm.updateInput {$0.speed=value}}),
            planning:controls,supplementalDetail:$detail,supplementalDetailTitle:language.text(.spatialDetails),information:information,
            settledPerspectiveNoticeKeys:settledResultKeys,
            usesStandardTitle:true,fitsLongTitle:true,showsPalette:true,
            pairedLeftContent:{ layout in
                AnyView(VStack(spacing:layout.groupSpacing) {
                    VStack(spacing:0) {
                        Text(language.text(.positionQuestion)).foregroundStyle(HUDStyle.labelColor)
                        Text((vm.record?.configuration.freePractice == true || !subscription.isPremium) ? "\(vm.record?.questionNumber ?? 1)" : "\(vm.record?.questionNumber ?? 1)/15")
                        ViewThatFits(in: .horizontal) {
                            Text(language.text(.historySuccessRate)).fixedSize()
                            Text(language.text(.railRateShort))
                        }
                        .foregroundStyle(HUDStyle.labelColor)
                        .accessibilityLabel(language.text(.historySuccessRate))
                        Text(vm.busy ? "—" : vm.record?.successRate ?? "—")
                    }.font(.btCaption2).monospacedDigit().foregroundStyle(.white)
                        .frame(height:layout.topDiameter+14).accessibilityElement(children:.combine)
                        .accessibilityIdentifier(vm.identifier+".questionInfo")
                    BTTeachingAimRuler(layout:layout,enabled:vm.canAdjust,onNudge:vm.nudgeAim,degreesPerPoint:0.2)
                        .accessibilityIdentifier(vm.identifier+".aimWheel")
                    let actions=layout.horizontalActions ? AnyLayout(HStackLayout(spacing:layout.groupSpacing)) : AnyLayout(VStackLayout(spacing:layout.groupSpacing))
                    actions {
                        BTHUDCompactAction(title:language.text(.tableRetryShort),symbol:"arrow.uturn.backward",size:layout.auxiliarySize,action:vm.retry)
                            .disabled(!vm.canRetry).accessibilityIdentifier(vm.identifier+".retry").accessibilityLabel(language.text(.layoutRetryShot))
                            .freeControlItem("shot.undo", key: .layoutRetryShot)
                        if vm.showsDemonstration {
                            BTPracticeDemonstrationButton(enabled:vm.canDemonstrate,size:layout.auxiliarySize,
                                identifier:vm.identifier+".demonstration",action:vm.demonstrate)
                        } else {
                            BTHUDCompactAction(title:language.text(.layoutReplay),symbol:"play.rectangle",size:layout.auxiliarySize,action:vm.replay)
                                .disabled(!vm.canReplay).accessibilityIdentifier(vm.identifier+".replay").freeControlItem("shot.replay", key: .layoutReplay)
                        }
                    }.overlay(alignment:.bottomTrailing) {
                        BTSpatialElevationWheel(value:vm.displayedInput.elevation,enabled:vm.canAdjust,
                            width:max(96,min(144,layout.rulerLength)),onNudge:vm.nudgeElevation,identifier:vm.identifier+".elevation")
                            .alignmentGuide(.trailing) { _ in -layout.groupSpacing }
                    }
                }.frame(width:layout.columnWidth))
            },title:{Text(title)},leftContent:{_ in EmptyView()},status:{EmptyView()})
        .overlay(alignment:.topLeading) {
            #if DEBUG
            if SpatialRuntimeProbe.enabled {
                TimelineView(.periodic(from:.now,by:0.25)) { _ in
                    Color.clear.frame(width:1,height:1).accessibilityElement().allowsHitTesting(false)
                        .accessibilityIdentifier(vm.identifier+".timingProbe").accessibilityValue(vm.timingJSON)
                    Color.clear.frame(width:1,height:1).accessibilityElement().allowsHitTesting(false)
                        .accessibilityIdentifier(vm.identifier+".poseTimingProbe").accessibilityValue(vm.timingJSON)
                }
            }
            if ProcessInfo.processInfo.arguments.contains("-spatialQuiz.probe") {
                GeometryReader { proxy in
                    Color.clear.frame(width:1,height:1).accessibilityElement()
                        .accessibilityIdentifier(vm.identifier+".viewport")
                        .accessibilityValue(Text(verbatim:"\(proxy.size.width),\(proxy.size.height)"))
                }.allowsHitTesting(false)
            }
            #endif
        }
    }
}

extension SpatialQuizJudgement.Outcome {
    var text:String {
        switch self {
        case .success: return "成功"
        case .failure(let reason):
            switch reason {
            case .cuePotted: return "母球落袋"
            case .cueOutside: return "母球飞台"
            case .targetOutside: return "目标球飞台"
            case .obstaclePotted: return "黑八进袋"
            case .obstacleOutside: return "黑八飞台"
            case .wrongFirstContact: return "先碰到黑八"
            case .obstacleContact: return "碰到黑八"
            case .noTargetContact: return "未碰到目标球"
            case .cushionBeforeTarget: return "碰目标球前先吃库"
            case .noJumpOverObstacle: return "未跳过障碍球"
            case .noMasseAroundObstacle: return "未形成扎杆弧线"
            case .noCompletion: return "碰球后未进袋或吃库"
            }
        case .unconfirmed: return "本次未能完成计算，请重试"
        }
    }
}

private extension CueLanguage {
    // The retired obstacleContact ruling remains readable without applying it to new shots.
    static let spatialQuizKeys: [String: Key] = {
        let keys: [Key] = [
            .contactWon, .multiScratch, .spatialCueOff, .spatialObjectOff, .spatialEightPotted,
            .spatialEightOff, .spatialEightFirst, .spatialEightTouched, .spatialMiss, .spatialRailFirst,
            .spatialJumpFailed, .spatialMasseFailed, .spatialNoCompletion, .spatialUnconfirmed,
            .spatialStartFailed, .spatialDraftFailed, .spatialDataFailed, .spatialCalculationFailed,
            .spatialResultFailed, .spatialResave, .spatialStrokeFailed, .spatialRetryFailed,
            .spatialFinishFailed, .spatialDemoFailed, .spatialDemoCameraFailed,
            .spatialProgressFailed, .spatialReviewFailed, .positionNextFailed, .multiQuotaFailed
        ]
        return Dictionary(uniqueKeysWithValues: keys.map { (CueLanguage.simplified.text($0), $0) })
    }()

    func spatialQuizMessage(_ source: String) -> String {
        guard self != .simplified, let key = Self.spatialQuizKeys[source] else { return source }
        return text(key)
    }
}
