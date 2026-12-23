import SwiftUI
import SceneKit

/// Constraint solving keeps its own model and actions inside the shared daily table shell.
struct SiluTrainerView: View {
    @Environment(\.cueLanguage) private var language
    let initialBoard: BoardSnapshot?
    init(initialBoard: BoardSnapshot? = nil) { self.initialBoard = initialBoard }
    @State private var informationPanel: PlanningPanel?
    @StateObject private var vm = SiluTrainerViewModel(
        automaticRecommendationEnabled: TablePreferencesStore.shared.automaticRecommendation(for: .silu))
    @AppStorage("silu.breakGameBallCount") private var breakGameBallCount = 15
    @State private var showsToolChoices = false
    @ScaledMetric(relativeTo: .body) private var scaledToolWidth: CGFloat = 112
    private var toolChoicesWidth: CGFloat {
        language == .english ? min(172, max(156, scaledToolWidth)) : scaledToolWidth
    }
    private var busy: Bool { vm.isPlaying || vm.isComputing || vm.isAimTableDragging || vm.breakRunner?.isBusy == true }
    private func toolName(compact: Bool) -> String {
        switch vm.activeTool {
        case .region: language.text(compact ? .planningAreaShort : .planningArea)
        case .restPoint: language.text(compact ? .planningEndShort : .planningEnd)
        case .passPoint: language.text(compact ? .planningViaShort : .planningVia)
        }
    }

    @AppStorage("silu.allowSideSpin") private var savedAllowSideSpin = true
    @AppStorage("silu.basicPositionOnly") private var savedBasicPositionOnly = false
    @ObservedObject private var tablePreferences = TablePreferencesStore.shared
    private var spinTransparency: Double {
        get { tablePreferences.snapshot(for: .silu)[.transparency] }
        nonmutating set { tablePreferences.apply(.transparency, value: newValue, to: .silu) }
    }
    private var hides3DAssists: Bool { !tablePreferences.snapshot(for: .silu).enabled(.shows3DTrajectory) }
    var body: some View {
        BTTeachingTablePage(vm: vm, titleLabel: language.text(.proBenefitSolver), identifier: "silu", preferencePage: .silu,
            velocity: velocity, planning: controls,
            usesStandardTitle: true,
            pairedLeftContent: { layout in vm.isBreakMode ? AnyView(breakControls(layout)) : AnyView(leftControls(layout)) },
            title: { EmptyView() },
            leftContent: { _ in EmptyView() },
            status: { informationOverlay }, onPalettePlace: { vm.placeFromPalette($0, atWorld: $1) })
        .sheet(item: $informationPanel) { panel in
            PlanningInformationSheet(panel: panel, sections: informationSections(panel))
        }
        #if DEBUG
        .overlay(alignment: .bottom) {
            if DailyLayoutProbe.enabled || ProcessInfo.processInfo.arguments.contains("-v79.siluCameraBoard") {
                Color.clear.frame(width: 1, height: 1).allowsHitTesting(false)
                    .accessibilityElement().accessibilityIdentifier("silu.layoutState")
                    .accessibilityValue(Text(verbatim: "target=\(vm.selectedTargetKey ?? "none") pocket=\(vm.selectedPocketIndex) tool=\(vm.activeTool) solutions=\(vm.solutions.count) index=\(vm.currentIndex) adjusted=\(vm.isSolutionAdjusted) spinX=\(vm.spinX) spinY=\(vm.spinY) velocity=\(vm.velocity) break=\(vm.isBreakMode) constraint=\(vm.hasConstraint) drawing=\(vm.isDrawingConstraint) computing=\(vm.isComputing)"))
            }
        }
        #endif
    }

    private func applyV79CameraFixture() {
        #if DEBUG
        guard ProcessInfo.processInfo.arguments.contains("-v79.siluCameraBoard") else { return }
        // Input fixture only: the UI test draws the constraint and presses the real strike button.
        vm.loadBoard(.init(onTable: [PositionPlayBall.cueKey: .init(x: 0.5, y: 0.36),
                                    "_1": .init(x: 0.5, y: 0.16)]))
        vm.selectPocket(at: 4)
        #endif
    }

    private func breakControls(_ metrics: BTTeachingInstrumentLayout) -> some View {
        VStack(spacing: metrics.groupSpacing) {
            breakEntry(metrics)
            BTTeachingAimRuler(layout: metrics, enabled: !busy && !vm.temporaryTopDownActive,
                onNudge: { vm.breakRunner?.nudgeAim(byDegrees: $0) },
                degreesPerPoint: vm.breakRunner?.aimWheelDegreesPerPoint ?? AimWheelGain.defaultDegreesPerPoint)
        }
    }

    private func breakEntry(_ layout: BTTeachingInstrumentLayout) -> some View {
        Button {
            showsToolChoices = false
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
            hides3DAssists: Binding(get: { hides3DAssists }, set: { tablePreferences.apply(.shows3DTrajectory, value: $0 ? 0 : 1, to: .silu) }),
            velocityRange: vm.isBreakMode ? BreakFlowRunner.breakVelocityRange : ShotTuning.velocityRange,
            instrumentsEnabled: (!busy || vm.isAdjustingSolution) && (vm.isBreakMode || vm.hasSolutions), isAnimating: busy,
            allowsObservationWhileAnimating: true, allowsClothObservation: !vm.isBreakMode,
            paletteEnabled: !busy && !vm.isBreakMode,
            showsPlacementHint: vm.informationEvent.kind != .failure,
            primaryKind: vm.isBreakMode ? .breakShot : (vm.isComputing && !vm.isAimTableDragging ? .calculating : .shoot),
            primaryEnabled: vm.isBreakMode ? !busy : vm.canStrike,
            onPrimary: {
                if let runner = vm.breakRunner {
                    runner.breakNow()
                } else { vm.play() }
            }, primaryControlID: vm.isBreakMode ? "break.strike" : "shot.strike", onPaletteTap: { key in
                if vm.onTableKeys.contains(key) { vm.pulseTableBall(key) } else { vm.placeFromPalette(key) }
            }, menuItems: menuItems, refreshTrajectory: { vm.redrawTrajectory() },
            applyPreferences: { vm.hides3DShotAssists = !$0.enabled(.shows3DTrajectory) }, onSetup: { vm.allowSideSpin = savedAllowSideSpin; vm.basicPositionOnly = savedBasicPositionOnly; vm.hides3DShotAssists = hides3DAssists; if let initialBoard { vm.loadBoard(initialBoard) }; applyV79CameraFixture() },
            boardMemoryImported: initialBoard != nil, onDisappear: { vm.stopForDismissal() },
            layoutEditingBlocked: showsToolChoices || vm.isDrawingConstraint,
            onAimNudged: vm.isBreakMode ? { vm.breakRunner?.nudgeAim(byDegrees: $0) } : nil,
            onAimDragActiveChanged: { vm.setAimTableDragging($0) },
            resolveP01AimPan: {
                guard !busy, !vm.temporaryTopDownActive, let runner = vm.breakRunner,
                      !runner.isBusy else { return nil }
                return { runner.nudgeAim(byDegrees: $0) }
            },
            closeupSnapshot: vm.solvedContactCloseup,
            closeupUnavailableReason: vm.solvedContactCloseup != nil ? nil : language.text(.planningNoCloseup),
            onSpinChange: { x, y in
                if let runner = vm.breakRunner { runner.spinX = x; runner.spinY = y }
                else { vm.adjustCurrentSolution(spinX: x, spinY: y) }
            },
            constraintInput: busy || vm.isBreakMode ? nil : TableConstraintInput(
                tap: { point in
                    if vm.activeTool != .region { vm.toolDrag(startNormalized: point, currentNormalized: point, ended: true) }
                },
                drag: vm.toolDrag, cancel: vm.cancelConstraintDrag),
            breakGameSelection: Binding(get: { breakGameBallCount }, set: { count in
                breakGameBallCount = count
                showsToolChoices = false
                vm.selectBreakGame(BreakFlowRunner.game(forBallCount: count))
            }))
    }

    private func leftControls(_ layout: BTTeachingInstrumentLayout) -> some View {
        VStack(spacing: layout.groupSpacing) {
            VStack(spacing: layout.groupSpacing) {
                breakEntry(layout).frame(height: layout.topDiameter + 14)
                BTTeachingAimRulerSpace(layout: layout)
                    .frame(height: layout.rulerLength + 30)
                    .overlay(alignment: .top) {
                        VStack(spacing: layout.groupSpacing) {
                            toolChoiceButton
                            action(language.text(.planningClear), "eraser", "silu.clearConstraint", enabled: !busy && vm.hasConstraint) { vm.clearConstraint() }
                                .freeControlItem("planning.clearConstraint", key: .layoutClearConstraints)
                        }
                    }
            }
            .overlay(alignment: .bottom) {
                TeachingSolutionButton(count: vm.solutions.count, currentIndex: vm.currentIndex,
                    enabled: !busy && !vm.temporaryTopDownActive, next: { vm.nextSolution() },
                    isModified: vm.isSolutionAdjusted)
                    .freeControlItem("planning.nextSolution", key: .layoutNextSolution)
                    .frame(width: layout.horizontalActions ? layout.auxiliarySize * 2 + layout.groupSpacing : layout.columnWidth, alignment: layout.horizontalActions ? .leading : .center)
                    .frame(width: layout.columnWidth, alignment: layout.horizontalActions ? .trailing : .center)
            }
            let actions = layout.horizontalActions
                ? AnyLayout(HStackLayout(spacing: layout.groupSpacing))
                : AnyLayout(VStackLayout(spacing: layout.groupSpacing))
            actions {
                BTHUDCompactAction(title: language.text(.tableRetryShort), symbol: "arrow.uturn.backward", size: layout.auxiliarySize) { vm.undoLastShot() }
                    .disabled(busy || vm.temporaryTopDownActive || !vm.canUndoShot)
                    .accessibilityLabel(language.text(.layoutRetryShot))
                    .accessibilityIdentifier("silu.undo").freeControlItem("shot.undo", key: .layoutRetryShot)
                BTHUDCompactAction(title: language.text(.layoutReplay), symbol: "play.rectangle", size: layout.auxiliarySize) { vm.replayLastShot() }
                    .disabled(busy || vm.temporaryTopDownActive || !vm.canPlayback)
                    .accessibilityIdentifier("silu.replay").freeControlItem("shot.replay", key: .layoutReplay)
            }
            .frame(width: layout.horizontalActions ? layout.auxiliarySize * 2 + layout.groupSpacing : layout.auxiliarySize)
            .frame(width: layout.columnWidth, alignment: layout.horizontalActions ? .trailing : .center)
        }.frame(width: layout.columnWidth)
    }
    private var toolChoiceButton: some View {
        Button { showsToolChoices.toggle() } label: {
            Text(toolName(compact: true)).font(.btCaption).foregroundStyle(.white)
                .lineLimit(1).minimumScaleFactor(0.75).frame(width: 44, height: 44)
                .background { BTHUDControlBackground(shape: RoundedRectangle(cornerRadius: BTRadius.md)) }
                .overlay(RoundedRectangle(cornerRadius: BTRadius.md).stroke(HUDStyle.hairline, lineWidth: HUDStyle.hairlineWidth))
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topTrailing) { TeachingMenuIndicator().allowsHitTesting(false) }
        .disabled(busy).opacity(busy ? 0.4 : 1)
        .accessibilityLabel(toolName(compact: false))
        .accessibilityIdentifier("silu.tool")
        .freeControlItem("planning.constraintTool", key: .layoutConstraintTool)
        .background {
            SiluToolPopover(isPresented: $showsToolChoices, width: toolChoicesWidth,
                            content: AnyView(toolChoices))
        }
        .onChange(of: busy) { _, active in if active { showsToolChoices = false } }
    }

    private var toolChoices: some View {
        VStack(spacing: 0) {
            toolChoice(language.text(.planningArea), tool: .region, id: "region")
            toolChoice(language.text(.planningEnd), tool: .restPoint, id: "restPoint")
            toolChoice(language.text(.planningVia), tool: .passPoint, id: "passPoint")
        }
        .padding(.vertical, Spacing.xs)
        .frame(width: toolChoicesWidth)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func toolChoice(_ title: String, tool: SiluTrainerViewModel.Tool, id: String) -> some View {
        Button { vm.activeTool = tool; showsToolChoices = false } label: {
            HStack(spacing: Spacing.sm) {
                BTSelectionIndicator(isSelected: vm.activeTool == tool)
                Text(title).foregroundStyle(.btText).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .font(.btBody)
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("silu.tool." + id)
        .accessibilityValue(language.text(vm.activeTool == tool ? .selected : .notSelected))
        .accessibilityAddTraits(vm.activeTool == tool ? .isSelected : [])
    }

    private func action(_ title: String, _ icon: String, _ id: String, enabled: Bool, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            VStack(spacing: 1) { Image(systemName: icon).font(.system(size: 17)); Text(title).font(.system(size: 10)) }
                .frame(width: 44, height: 44).background { BTHUDControlBackground(shape: RoundedRectangle(cornerRadius: 12)) }
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(HUDStyle.hairline, lineWidth: HUDStyle.hairlineWidth))
        }.buttonStyle(BTHUDPressStyle()).disabled(!enabled).opacity(enabled ? 1 : 0.4).accessibilityLabel(title).accessibilityIdentifier(id)
    }
    private var menuItems: [DailyHUDMenuItem] {
        var items: [DailyHUDMenuItem] = [
            .init(id: "silu.help", group: .help, title: language.text(.planningHelp), disclosure: true, disabled: vm.isBreakMode, action: { informationPanel = .help }),
            .automaticRecommendation(enabled: vm.automaticRecommendationEnabled, disabled: busy || vm.isBreakMode) {
                let enabled = !vm.automaticRecommendationEnabled
                vm.setAutomaticRecommendation(enabled)
                tablePreferences.setAutomaticRecommendation(enabled, for: .silu)
            },
            .init(id: "silu.solveOptions", title: language.text(.tableSolveRange)),
            .init(id: "silu.sideSpin", group: .solve, title: language.text(.planningSpin), selected: vm.allowSideSpin, disabled: busy || vm.isBreakMode, action: { vm.allowSideSpin.toggle(); savedAllowSideSpin = vm.allowSideSpin }),
            .init(id: "silu.basicOnly", group: .solve, title: language.text(.planningBasic), selected: vm.basicPositionOnly, disabled: busy || vm.isBreakMode, action: { vm.basicPositionOnly.toggle(); savedBasicPositionOnly = vm.basicPositionOnly })]
        if !vm.isBreakMode {
            items += [.init(id: "silu.clear", group: .formation, title: language.text(.tableClear), disabled: busy, action: { vm.clearTable() })]
        }
        return items
    }
    @ViewBuilder private var informationOverlay: some View {
        if let runner = vm.breakRunner {
            if let message = runner.actionRequiredMessage {
                BTTeachingInformationLayer(items: [.init(text: language.dailyMessage(message))])
            }
        } else {
            PlanningInformationOverlay(page: "silu", event: vm.informationEvent, prompt: compactPrompt,
                solution: vm.currentSolution, busy: busy,
                setupComplete: vm.hasConstraint && vm.selectedTargetKey != nil && vm.selectedPocketIndex >= 0, introduction: language.text(.planningIntro))
        }
    }
    // This raw prompt is part of the notice identity. Translate only when drawing it.
    private var compactPrompt: String? {
        if !vm.onTableKeys.contains(PositionPlayBall.cueKey) { return CueLanguage.simplified.text(.planningCue) }
        if vm.selectedTargetKey == nil { return CueLanguage.simplified.text(.planningSelectBall) }
        if vm.selectedPocketIndex < 0 { return CueLanguage.simplified.text(.planningSelectPocket) }
        guard !vm.hasConstraint else { return nil }
        switch vm.activeTool {
        case .region: return CueLanguage.simplified.text(.planningDraw)
        case .restPoint: return CueLanguage.simplified.text(.planningMarkEnd)
        case .passPoint: return CueLanguage.simplified.text(.planningMarkVia)
        }
    }
    private func informationSections(_ panel: PlanningPanel) -> [(String, String)] {
        var sections: [(String, String)] = []
        if vm.informationEvent.kind == .failure { sections.append((language.text(.planningIssue), language.planningMessage(vm.informationEvent.text))) }
        else if let prompt = compactPrompt { sections.append((language.text(.planningStep), language.planningMessage(prompt))) }
        sections += [
            (language.text(.planningSet), language.text(.planningSetHelp)),
            (language.text(.planningTools), [language.text(.planningAreaHelp), language.text(.planningEndHelp),
                language.text(.planningViaHelp), language.text(.planningMoveHelp)].joined(separator: "\n")),
            (language.text(.planningAdjust), language.text(.planningAdjustHelp))
        ]
        return sections
    }
}

/// SwiftUI on iOS 17 may ignore arrowEdge. Restrict the native popover to an
/// upward arrow so its body always opens below the tool, clear of the palette.
private struct SiluToolPopover: UIViewControllerRepresentable {
    @Binding var isPresented: Bool
    let width: CGFloat
    let content: AnyView

    func makeCoordinator() -> Coordinator { Coordinator(isPresented: $isPresented) }
    func makeUIViewController(context: Context) -> UIViewController {
        let anchor = UIViewController()
        anchor.view.backgroundColor = .clear
        anchor.view.isUserInteractionEnabled = false
        return anchor
    }
    func updateUIViewController(_ anchor: UIViewController, context: Context) {
        let coordinator = context.coordinator
        coordinator.isPresented = $isPresented
        guard isPresented else {
            coordinator.host?.dismiss(animated: true)
            coordinator.host = nil
            return
        }
        if let host = coordinator.host {
            host.rootView = content
            return
        }
        DispatchQueue.main.async {
            guard coordinator.isPresented.wrappedValue, coordinator.host == nil,
                  anchor.view.window != nil else { return }
            let host = UIHostingController(rootView: content)
            host.modalPresentationStyle = .popover
            host.view.backgroundColor = .clear
            host.preferredContentSize = host.sizeThatFits(in: CGSize(width: width, height: 600))
            if let popover = host.popoverPresentationController {
                popover.sourceView = anchor.view
                popover.sourceRect = anchor.view.bounds
                popover.permittedArrowDirections = .up
                popover.delegate = coordinator
            }
            coordinator.host = host
            anchor.present(host, animated: true)
        }
    }
    static func dismantleUIViewController(_ uiViewController: UIViewController, coordinator: Coordinator) {
        coordinator.host?.dismiss(animated: false)
        coordinator.host = nil
    }
    final class Coordinator: NSObject, UIPopoverPresentationControllerDelegate {
        var isPresented: Binding<Bool>
        var host: UIHostingController<AnyView>?
        init(isPresented: Binding<Bool>) { self.isPresented = isPresented }
        func adaptivePresentationStyle(for controller: UIPresentationController) -> UIModalPresentationStyle { .none }
        func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
            host = nil
            isPresented.wrappedValue = false
        }
    }
}
