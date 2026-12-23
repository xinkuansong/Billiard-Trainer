import SwiftUI
import SceneKit

/// Constraint solving keeps its own model and actions inside the shared daily table shell.
struct PlanThreeView: View {
    @Environment(\.cueLanguage) private var language
    let initialBoard: BoardSnapshot?
    init(initialBoard: BoardSnapshot? = nil) { self.initialBoard = initialBoard }
    @State private var informationPanel: PlanningPanel?
    @StateObject private var vm = PlanThreeViewModel()
    @State private var pocketOrientation = PocketDisplay.Orientation.landscape
    @AppStorage("planThree.breakGameBallCount") private var breakGameBallCount = 15
    private var busy: Bool { vm.isPlaying || vm.isComputing || vm.isAimTableDragging || vm.breakRunner?.isBusy == true }

    @ObservedObject private var tablePreferences = TablePreferencesStore.shared
    private var spinTransparency: Double {
        get { tablePreferences.snapshot(for: .planThree)[.transparency] }
        nonmutating set { tablePreferences.apply(.transparency, value: newValue, to: .planThree) }
    }
    private var hides3DAssists: Bool { !tablePreferences.snapshot(for: .planThree).enabled(.shows3DTrajectory) }
    var body: some View {
        BTTeachingTablePage(vm: vm, titleLabel: language.text(.proBenefitPlanThree), identifier: "planthree", preferencePage: .planThree,
            velocity: velocity, planning: controls,
            usesStandardTitle: true,
            onPocketOrientationChange: { pocketOrientation = $0 },
            pairedLeftContent: { layout in
                vm.isBreakMode ? AnyView(breakControls(layout)) : AnyView(planningControls(layout))
            },
            title: { EmptyView() },
            leftContent: { _ in EmptyView() },
            status: { informationOverlay }, onPalettePlace: { vm.placeFromPalette($0, atWorld: $1) })
        .toolUsageSession(.planThree)
        #if DEBUG
        .overlay(alignment: .bottom) {
            if DailyLayoutProbe.enabled {
                Color.clear.frame(width: 1, height: 1).allowsHitTesting(false)
                    .accessibilityElement().accessibilityIdentifier("planthree.layoutState")
                    .accessibilityValue(Text(verbatim: "target=\(vm.ball1Key ?? "none") second=\(vm.ball2Key ?? "none") third=\(vm.ball3Key ?? "none") pocket=\(vm.pocket1Index) secondPocket=\(vm.pocket2Index) armed=\(vm.armedRole?.rawValue ?? -1) tool=\(vm.activeTool) constraint=\(String(describing: vm.draft)) solutions=\(vm.solutions.count) index=\(vm.currentIndex) adjusted=\(vm.isSolutionAdjusted) spinX=\(vm.spinX) spinY=\(vm.spinY) velocity=\(vm.velocity) rings=\(vm.scene.rootNode.childNodes.filter { $0.name?.hasPrefix("planthree.roleRing.") == true }.count) recommended=\(vm.recommendedRegion != nil) break=\(vm.isBreakMode)"))
            }
        }
        #endif
        .sheet(item: $informationPanel) { panel in
            PlanningInformationSheet(panel: panel, sections: informationSections(panel))
        }
    }

    private func breakControls(_ metrics: BTTeachingInstrumentLayout) -> some View {
        VStack(spacing: metrics.groupSpacing) {
            breakEntry(metrics)
            BTTeachingAimRuler(layout: metrics, enabled: !busy && !vm.temporaryTopDownActive,
                onNudge: { vm.nudgeP01BreakAim(byDegrees: $0) },
                degreesPerPoint: vm.breakRunner?.aimWheelDegreesPerPoint ?? AimWheelGain.defaultDegreesPerPoint)
        }
    }

    private func breakEntry(_ layout: BTTeachingInstrumentLayout) -> some View {
        Button {
            if let runner = vm.breakRunner { runner.reRack() }
            else { vm.startBreakFlow(game: BreakFlowRunner.game(forBallCount: breakGameBallCount)) }
            if vm.cameraMode == .perspective3D { vm.requestPlayerView(.thirdPerson) }
        } label: {
            VStack(spacing: 2) {
                BreakRackGlyph(color: HUDStyle.valueMeasured, size: layout.topDiameter - 1, hollowBalls: true)
                    .btHUDActionContent()
                    .frame(width: layout.topDiameter, height: layout.topDiameter)
                    .background { BTHUDControlBackground(shape: Circle()) }
                    .overlay(Circle().stroke(HUDStyle.hairline, lineWidth: 1))
                Text(language.text(vm.isBreakMode ? .spatialRackShort : .layoutBreak)).font(.btMicro).btHUDActionContent()
            }.frame(width: layout.columnWidth).contentShape(Rectangle())
        }
        .buttonStyle(BTHUDPressStyle())
        .disabled(busy || vm.temporaryTopDownActive || vm.cameraTransitionBusy)
        .opacity(busy || vm.temporaryTopDownActive || vm.cameraTransitionBusy ? 0.3 : 1)
        .accessibilityLabel(language.text(vm.isBreakMode ? .spatialRackShort : .layoutBreak))
        .accessibilityValue((vm.breakRunner?.game ?? BreakFlowRunner.game(forBallCount: breakGameBallCount)).hudTitle(in: language))
        .accessibilityIdentifier(vm.isBreakMode ? "break.rerack" : "break.entry")
        .freeControlItem(vm.isBreakMode ? "break.rerack" : "break.entry", key: vm.isBreakMode ? .layoutRerack : .layoutBreak)
    }

    private var velocity: Binding<Double> {
        Binding(get: { vm.breakRunner?.velocity ?? vm.velocity }, set: {
            if let runner = vm.breakRunner { runner.velocity = $0 }
            else { vm.adjustCurrentSolution(velocity: $0) }
        })
    }
    private var spinX: Binding<Double> {
        Binding(get: { vm.breakRunner?.spinX ?? vm.spinX }, set: {
            if let runner = vm.breakRunner { runner.spinX = $0 }
            else { vm.adjustCurrentSolution(spinX: $0) }
        })
    }
    private var spinY: Binding<Double> {
        Binding(get: { vm.breakRunner?.spinY ?? vm.spinY }, set: {
            if let runner = vm.breakRunner { runner.spinY = $0 }
            else { vm.adjustCurrentSolution(spinY: $0) }
        })
    }
    private var controls: BTTablePlanningControls {
        BTTablePlanningControls(spinX: spinX, spinY: spinY, transparency: Binding(get: { spinTransparency }, set: { spinTransparency = $0 }),
            hides3DAssists: Binding(get: { hides3DAssists }, set: { tablePreferences.apply(.shows3DTrajectory, value: $0 ? 0 : 1, to: .planThree) }),
            velocityRange: vm.isBreakMode ? BreakFlowRunner.breakVelocityRange : ShotTuning.velocityRange,
            instrumentsEnabled: (!busy || vm.isAdjustingSolution) && (vm.isBreakMode || vm.hasSolutions), isAnimating: busy,
            allowsObservationWhileAnimating: vm.isTeachingShotRolling, allowsClothObservation: !vm.isBreakMode,
            paletteEnabled: !busy && !vm.isBreakMode,
            showsPlacementHint: !vm.canUndoShot && vm.informationEvent.kind != .failure,
            primaryKind: vm.isBreakMode ? .breakShot : vm.primaryKind,
            primaryEnabled: !busy && !vm.temporaryTopDownActive && !vm.cameraTransitionBusy,
            onPrimary: {
                if let runner = vm.breakRunner {
                    runner.breakNow()
                } else { vm.requestPrimaryAction() }
            }, primaryControlID: vm.isBreakMode ? "break.strike" : "shot.strike", onPaletteTap: { key in
                if vm.onTableKeys.contains(key) {
                    if PositionPlayBall.isCue(key) { vm.pulseTableBall(key) }
                    else { vm.selectPaletteBall(key) }
                } else { vm.placeFromPalette(key) }
            }, menuItems: menuItems, refreshTrajectory: { vm.redrawTrajectory() },
            applyPreferences: { vm.hides3DShotAssists = !$0.enabled(.shows3DTrajectory) }, onSetup: { vm.hides3DShotAssists = hides3DAssists; if let initialBoard { vm.loadBoard(initialBoard) }; applyUITestHooksIfNeeded(); vm.activeTool = .none },
            boardMemoryImported: initialBoard != nil, onDisappear: { vm.stopForDismissal() },
            layoutEditingBlocked: informationPanel != nil || vm.breakRunner?.showsConfirm == true,
            onAimNudged: vm.isBreakMode ? { vm.breakRunner?.nudgeAim(byDegrees: $0) } : nil,
            onAimDragActiveChanged: { vm.setAimTableDragging($0) },
            resolveP01AimPan: { vm.canNudgeP01BreakAim ? { vm.nudgeP01BreakAim(byDegrees: $0) } : nil },
            showsAimCloseupSetting: false,
            showsTrajectorySetting: false,
            showsSeparationSetting: false,
            onSpinChange: { x, y in
                if let runner = vm.breakRunner { runner.spinX = x; runner.spinY = y }
                else { vm.adjustCurrentSolution(spinX: x, spinY: y) }
            },
            paletteRoles: vm.paletteRoles, paletteRoleDescription: { vm.paletteRoleDescription($0, orientation: pocketOrientation, language: language) },
            onPaletteClearRole: { vm.clearPaletteRole($0) }, breakGameSelection: Binding(get: { breakGameBallCount }, set: { count in
                breakGameBallCount = count
                vm.selectBreakGame(BreakFlowRunner.game(forBallCount: count))
            }))
    }

    private func planningControls(_ layout: BTTeachingInstrumentLayout) -> some View {
        VStack(spacing: layout.groupSpacing) {
            VStack(spacing: layout.groupSpacing) {
                breakEntry(layout).frame(height: layout.topDiameter + 14)
                BTTeachingAimRulerSpace(layout: layout)
                    .frame(height: layout.rulerLength + 30)
                    .overlay(alignment: .bottom) {
                        TeachingSolutionButton(count: vm.solutions.count, currentIndex: vm.currentIndex,
                            enabled: !busy && !vm.temporaryTopDownActive, next: { vm.nextSolution() },
                            isModified: vm.isSolutionAdjusted)
                            .freeControlItem("planning.nextSolution", key: .layoutNextSolution)
                            .frame(width: layout.horizontalActions ? layout.auxiliarySize * 2 + layout.groupSpacing : layout.columnWidth, alignment: layout.horizontalActions ? .leading : .center)
                            .frame(width: layout.columnWidth, alignment: layout.horizontalActions ? .trailing : .center)
                    }
            }
            let actions = layout.horizontalActions
                ? AnyLayout(HStackLayout(spacing: layout.groupSpacing))
                : AnyLayout(VStackLayout(spacing: layout.groupSpacing))
            actions {
                BTHUDCompactAction(title: language.text(vm.canGoToPreviousStep || !vm.canUndoShot ? .planningBackShort : .tableRetryShort),
                    symbol: "arrow.uturn.backward", size: layout.auxiliarySize) {
                    if vm.canGoToPreviousStep { vm.goToPreviousStep() } else { vm.undoLastShot() }
                }.disabled(busy || vm.temporaryTopDownActive || !(vm.canGoToPreviousStep || vm.canUndoShot))
                    .accessibilityLabel(language.text(vm.canGoToPreviousStep || !vm.canUndoShot ? .layoutPreviousStep : .layoutRetryShot))
                    .accessibilityIdentifier("planthree.undo")
                    .freeControlItem("shot.undo", key: vm.canGoToPreviousStep || !vm.canUndoShot ? .layoutPreviousStep : .layoutRetryShot)
                BTHUDCompactAction(title: language.text(.layoutReplay), symbol: "play.rectangle", size: layout.auxiliarySize) { vm.replayLastShot() }
                    .disabled(busy || vm.temporaryTopDownActive || !vm.canPlayback)
                    .accessibilityIdentifier("planthree.replay")
                    .freeControlItem("shot.replay", key: .layoutReplay)
            }
        }.frame(width: layout.columnWidth)
    }

    private var menuItems: [DailyHUDMenuItem] {
        var items: [DailyHUDMenuItem] = []
        items.append(.init(id: "planthree.help", group: .help, title: language.text(.planningHelp), disclosure: true, disabled: vm.isBreakMode,
                           action: { informationPanel = .help }))
        return items
    }

    private func applyUITestHooksIfNeeded() {
        let args = ProcessInfo.processInfo.arguments
        for scenario in ["threeBall", "threeBallDimmed", "twoBallDimmed", "twoBall", "oneBall", "cleared", "cornerReturn"]
            where args.contains("-planThree.\(scenario)") {
            vm.uiTestConfigure(scenario)
            return
        }
    }
    @ViewBuilder private var informationOverlay: some View {
        if let runner = vm.breakRunner {
            if let message = runner.actionRequiredMessage {
                BTTeachingInformationLayer(items: [.init(text: language.dailyMessage(message))])
            }
        } else {
            PlanningInformationOverlay(page: "planthree", event: vm.informationEvent, prompt: nil,
                solution: vm.informationEvent.text.isEmpty ? nil : vm.currentSolution, busy: busy,
                setupComplete: true, introduction: "")
        }
    }
    private var compactPrompt: String? { vm.missingSelection }
    private func informationSections(_ panel: PlanningPanel) -> [(String, String)] {
        var sections: [(String, String)] = []
        if vm.informationEvent.kind == .failure { sections.append((language.text(.planningIssue), language.planningMessage(vm.informationEvent.text))) }
        else if let prompt = compactPrompt { sections.append((language.text(.planningStep), language.planningMessage(prompt))) }
        sections += [
            (language.text(.planningPlan), language.text(.planningPlanHelp)),
            (language.text(.planningSetup), language.text(.planningSetupHelp)),
            (language.text(.planningUndo), language.text(.planningUndoHelp)),
            (language.text(.planningSolutions), language.text(.planningSolutionsHelp))
        ]
        return sections
    }
}
