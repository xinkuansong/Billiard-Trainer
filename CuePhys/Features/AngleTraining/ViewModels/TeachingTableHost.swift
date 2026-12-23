import SwiftUI
import Combine
import SceneKit

/// Geometry that can give a teaching page a new viewing direction after a temporary table edit.
struct TeachingTableCameraReference: Equatable {
    let cue: SIMD3<Float>?
    let target: ObjectIdentifier?
    let targetPosition: SIMD3<Float>?
    let pocket: Int
    let aim: SIMD3<Float>?
    let visibleObjectCount: Int
}

/// User-editable facts only; solver output and shot parameter previews are not decisions.
struct TeachingCameraDecisionInput: Equatable {
    struct Ball: Equatable {
        let key: String
        let position: SIMD3<Float>
    }
    let balls: [Ball]
    let choices: [String]
    let constraint: Data?

    init(scene: AngleTrainingScene, choices: [String], constraint: Data? = nil) {
        balls = scene.allBallNodes.keys.sorted().compactMap { key in
            guard let node = scene.allBallNodes[key], !node.isHidden else { return nil }
            return Ball(key: key, position: node.simdPosition)
        }
        self.choices = choices
        self.constraint = constraint
    }
}

/// A submission owns at most one public framing and one resolved-shaft refinement.
/// Manual observation, lifecycle changes and subsequent input revoke that ownership.
@MainActor
final class TeachingCameraDecisionState {
    enum Reason: Equatable { case selection, temporaryEdit, solution }
    var baseline: TeachingCameraDecisionInput?
    var temporaryEntry: TeachingCameraDecisionInput?
    var pending: TeachingCameraDecisionInput?
    var applying = false
    var selectionSubscription: AnyCancellable?
    private(set) var submissionCount = 0
    private(set) var refinementCount = 0
    private(set) var lastReason: Reason?

    func cancel() { pending = nil }
    func submit(_ input: TeachingCameraDecisionInput, reason: Reason) {
        pending = input
        submissionCount += 1
        lastReason = reason
    }
    func refined() { pending = nil; refinementCount += 1 }
}

/// One question entry can wait for write admission and SceneKit projection setup.
/// It is revoked by leaving, changing projection, or explicit camera observation.
@MainActor
final class TeachingQuestionCameraEntry {
    var questionID: UUID?
    var applying = false
    var selectionSubscription: AnyCancellable?
    func cancel() { questionID = nil }
}

/// Shared host contract for editable teaching diagrams. Geometry and simulation
/// remain in each model; camera transitions use the daily production rig.
@MainActor
protocol TeachingCameraHost: ObservableObject {
    var scene: AngleTrainingScene { get }
    var cameraMode: AngleTrainingScene.CameraMode { get set }
    var cameraTransitionBusy: Bool { get set }
    var temporaryTopDownActive: Bool { get set }
    var topDownContentRevision: Int { get set }
    var topDownSelectionChanged: Bool { get set }
    var currentPlayerAim: SCNVector3? { get }
    /// Editable teaching boards can observe the cue before a shot has been selected.
    var allowsCueOnlyObservation: Bool { get }
    var permitsFirstPersonAddress: Bool { get }
    var usesTeachingObjectObservation: Bool { get }
    var permitsTemporaryTopDown: Bool { get }
    var targetNode: SCNNode? { get }
    var permitsPocketPreview: Bool { get }
    var previewPocketAim: SCNVector3? { get }
    var selectedPocketIndex: Int { get }
    var teachingCameraDecision: TeachingCameraDecisionState? { get }
    var teachingCameraDecisionInput: TeachingCameraDecisionInput? { get }
    var teachingCameraDecisionReady: Bool { get }
    var teachingCameraDecisionEnabled: Bool { get }
    var teachingCameraDecisionResolvedAim: SCNVector3? { get }
    func teachingTopDownDidEnd(contentChanged: Bool)
    func teachingCameraProjectionDidChange()
    var teachingQuestionCameraEntry: TeachingQuestionCameraEntry? { get }
    var teachingQuestionCameraID: UUID? { get }
    var teachingQuestionCameraReady: Bool { get }
    func refreshTeachingQuestionCameraAim()
    func trainingObservedTopDown()
}

/// Transient button state. The layout editor and legacy HUD consume the same decision.
enum TeachingPrimaryAction: Equatable {
    case breakShot, calculating, shoot, shooting, retrySave, retryCalculation, skip, viewSummary
    case newRoute, stop, submit, nextQuestion, retry, nextShot, returnCueBall, rails

    func displayed(whileAiming: Bool) -> Self {
        whileAiming && self == .calculating ? .shoot : self
    }

    /// Keep HUD strings and existing diagnostic snapshots independent of the editor language.
    var legacyTitle: String {
        switch self {
        case .breakShot: "开球"
        case .calculating: "计算中"
        case .shoot: "击球"
        case .shooting: "击球中"
        case .retrySave: "重试保存"
        case .retryCalculation: "重试计算"
        case .skip: "跳过"
        case .viewSummary: "查看总结"
        case .newRoute: "新轨迹"
        case .stop: "停止"
        case .submit: "提交"
        case .nextQuestion: "下一题"
        case .retry: "重试"
        case .nextShot: "下一杆"
        case .returnCueBall: "放回母球"
        case .rails: "库数"
        }
    }
}

/// Editing is separate from the shared camera contract so read-only quizzes reuse it.
@MainActor
protocol TeachingTableHost: TeachingCameraHost {
    var selectedTargetKey: String? { get }
    var onTableKeys: [String] { get }
    var isBreakMode: Bool { get }
    var draggableBalls: [SCNNode] { get }
    var selectableBalls: [SCNNode] { get }
    var isDragging: Bool { get }
    func suspendTeachingActivity()
    func resumeTeachingActivity()
    func applyGhostBallStyle(_ style: GhostBallStyle)
    func setupScene()
    func selectPocket(at index: Int)
    func selectTarget(key: String)
    func placeFromPalette(_ key: String)
    func palettePlacement(_ key: String, atWorld world: SCNVector3) -> SCNVector3?
    func removeFromTable(_ key: String)
    func dragBegan(node: SCNNode)
    func dragMoved(node: SCNNode, worldPosition: SCNVector3)
    func dragEnded(node: SCNNode)
}

extension TeachingTableHost {
    var isBreakMode: Bool { false }

    /// Match numbered slots to physical shot names only while the final board is displayed.
    func practiceTableKeys(_ objects: [(String?, String)], pocketed: [String]) -> [String] {
        var keys = pocketed.contains(ShotInput.cueBallName) ? [] : [PositionPlayBall.cueKey]
        for (key, name) in objects where !pocketed.contains(name) {
            if let key { keys.append(key) }
        }
        return keys
    }
    func applyGhostBallStyle(_ style: GhostBallStyle) { scene.ghostBallStyle = style }
    func beginTableBallDrag(_ node: SCNNode) {
        if node === scene.cueBallNode, cameraMode == .perspective3D {
            scene.cameraRig?.beginP01CueDrag(at: node.simdPosition)
        }
        dragBegan(node: node)
    }

    func endTableBallDrag(_ node: SCNNode) {
        // Finish the page's placement first so the camera uses its legal drop and final shaft.
        dragEnded(node: node)
        if node === scene.cueBallNode {
            scene.cameraRig?.endP01CueDrag(at: node.simdPosition, animated: !UIAccessibility.isReduceMotionEnabled)
        }
        commitTeachingCameraDecision()
    }

    func suspendTeachingActivity() {}
    func resumeTeachingActivity() {}
    /// Reads the exact contact currently rendered by the page's own predictor.
    func solvedContactCloseup(for prediction: ShotPrediction) -> AimCloseupSnapshot? {
        guard let cue = scene.cueBallNode, !cue.isHidden,
              let hit = prediction.firstCueImpact else { return nil }
        let key = hit.ball == ShotInput.targetBallName ? selectedTargetKey : hit.ball
        guard let target = hit.targetCenter ?? key.flatMap({ scene.allBallNodes[$0]?.position }) else { return nil }
        func point(_ p: SCNVector3) -> CGPoint { CGPoint(x: CGFloat(p.x), y: CGFloat(p.z)) }
        let end = TrajectoryRenderer.directionLineEnd(cue: cue.position, direction: prediction.cueStrikeDirection, scene: scene)
        guard var result = AimCloseupBuilder.solvedContact(
            cue: point(cue.position), target: point(target), ghost: point(hit.center),
            number: key.flatMap { PositionPlayBall.number(for: $0) }, ballRadius: CGFloat(AngleSceneCalculator.ballRadius),
            incoming: .init(start: point(cue.position), end: point(end))) else { return nil }
        if scene.effectiveTrajectoryDetail != .minimal {
            let route = prediction.cueRouteSections
            result.aimLine = nil
            result.cueSolidPath = route.solid.map(point)
            result.cueDashedPath = route.dashed.map(point)
        }
        return result
    }

}

extension TeachingCameraHost {
    var permitsPocketPreview: Bool { true }
    var previewPocketAim: SCNVector3? { nil }

    /// Question pages can only use the two positions already on the board.
    /// No solution, answer direction or next-ball pocket is read in that mode.
    func pocketPreviewControl(held: Binding<Bool>, enabled: Bool, publicPocketOnly: Bool,
                              didBegin: (() -> Void)? = nil) -> PocketPreviewControl {
        let available = enabled && cameraMode == .perspective3D && !temporaryTopDownActive
            && permitsPocketPreview && permitsTeachingPlayerView && !cameraTransitionBusy
        let line = available ? PocketPreviewLine(node: targetNode, pocketIndex: selectedPocketIndex) : nil
        return .init(held: held, line: line) { [weak self] selection in
            guard let self, self.permitsPocketPreview, !self.temporaryTopDownActive,
                  self.cameraMode == .perspective3D, let rig = self.scene.cameraRig,
                  rig.playerView != .firstPerson || self.permitsFirstPersonAddress,
                  selection == PocketPreviewLine(node: self.targetNode, pocketIndex: self.selectedPocketIndex)
            else { return false }
            let target = SCNVector3(selection.ball)
            let pocket: SCNVector3
            if publicPocketOnly {
                pocket = AngleSceneCalculator.pocketPositions(surfaceY: self.scene.surfaceY)[selection.pocketIndex]
            } else {
                pocket = self.previewPocketAim ?? AngleSceneCalculator.effectivePocketAimPoint(
                    targetBall: target, pocketIndex: selection.pocketIndex, surfaceY: self.scene.surfaceY)
            }
            guard rig.beginPocketPreview(target: target, pocket: pocket) else { return false }
            didBegin?()
            return true
        }
    }

    func teachingCameraProjectionDidChange() {}
    var teachingQuestionCameraEntry: TeachingQuestionCameraEntry? { nil }
    var teachingQuestionCameraID: UUID? { nil }
    var teachingQuestionCameraReady: Bool { false }
    func refreshTeachingQuestionCameraAim() {}

    func scheduleTeachingQuestionCameraEntry() {
        teachingQuestionCameraEntry?.questionID = cameraMode == .perspective3D ? teachingQuestionCameraID : nil
        presentTeachingQuestionCameraEntry()
    }
    func presentTeachingQuestionCameraEntry() {
        guard let entry = teachingQuestionCameraEntry, !entry.applying,
              let id = entry.questionID, id == teachingQuestionCameraID,
              teachingQuestionCameraReady, cameraMode == .perspective3D,
              scene.currentCameraMode == .perspective3D, !temporaryTopDownActive,
              scene.cameraRig?.p01ShotFrozen == false else { return }
        entry.applying = true
        defer { entry.applying = false }
        refreshTeachingQuestionCameraAim()
        if requestPlayerView(.thirdPerson, animated: false, resetThirdPerson: true)
            || scene.cameraRig?.thirdPersonEntryAwaitsLayout == true { entry.cancel() }
    }
    private var teachingCueOnlyBoard: Bool {
        allowsCueOnlyObservation && scene.allBallNodes.values.allSatisfy {
            $0.isHidden || $0 === scene.cueBallNode
        }
    }
    var teachingCameraDecision: TeachingCameraDecisionState? { nil }
    var teachingCameraDecisionInput: TeachingCameraDecisionInput? { nil }
    var teachingCameraDecisionReady: Bool { false }
    var teachingCameraDecisionEnabled: Bool { true }
    var teachingCameraDecisionResolvedAim: SCNVector3? { nil }

    func resetTeachingCameraDecision() {
        teachingCameraDecision?.cancel()
        teachingCameraDecision?.baseline = teachingCameraDecisionInput
    }

    /// Called by completed user actions, never by a solver delivery or preview update.
    func commitTeachingCameraDecision(force: Bool = false, resolvedByUpdate: Bool = false,
                                     reason: TeachingCameraDecisionState.Reason = .selection,
                                     useResolvedAim: Bool = true) {
        guard let decision = teachingCameraDecision, let input = teachingCameraDecisionInput else { return }
        guard !temporaryTopDownActive, scene.cameraRig?.isHoldingP01CueDrag != true else { return }
        let changed = decision.baseline != input
        decision.baseline = input
        guard teachingCameraDecisionEnabled, teachingCameraDecisionReady else { decision.cancel(); return }
        guard changed || force else { return }
        decision.cancel()
        guard cameraMode == .perspective3D, let rig = scene.cameraRig, !rig.p01ShotFrozen,
              let cue = scene.cueBallNode, !cue.isHidden,
              let target = targetNode, !target.isHidden else { return }
        let direction = SCNVector3(target.position.x - cue.position.x, 0, target.position.z - cue.position.z)
        guard direction.length() > 0.0001 else { return }
        if resolvedByUpdate { decision.submit(input, reason: .solution); return }
        // Public geometry works before a solution exists, without inventing an address pose.
        decision.applying = true
        defer { decision.applying = false }
        scene.discardSavedPerspectiveView()
        refreshObservationCameraContext()
        let resolvedAim = useResolvedAim ? teachingCameraDecisionResolvedAim : nil
        if rig.enterPlayerView(.thirdPerson, cue: cue.position, aim: resolvedAim ?? direction.normalized(),
            duration: UIAccessibility.isReduceMotionEnabled ? 0.1 : 0.95, surfaceTravel: 0.5,
            resetThirdPerson: true, strikeOverride: resolvedAim == nil ? cue.position : nil, turnPace: .selection120) {
            decision.submit(input, reason: reason)
            if resolvedAim != nil { decision.refined() }
        }
    }

    /// A late result may refine only the still-owned submission with identical input.
    func presentTeachingCameraDecision(update: () -> Void) {
        guard let decision = teachingCameraDecision, cameraMode == .perspective3D,
              !temporaryTopDownActive, let rig = scene.cameraRig, rig.p01AnchoredTransitions else {
            update(); return
        }
        let owns = teachingCameraDecisionEnabled && teachingCameraDecisionReady
            && decision.pending != nil && decision.pending == teachingCameraDecisionInput
        decision.applying = true
        defer { decision.applying = false }
        let result = rig.updateP01TargetCue(resolved: true, align: true, preservePose: !owns,
            animated: !UIAccessibility.isReduceMotionEnabled, returnToThirdPerson: owns, update: update)
        if owns, result != nil { decision.refined() }
    }

    var allowsCueOnlyObservation: Bool { false }
    /// Camera input only: never grants a shot, exposes an answer, or enables first person.
    var teachingObservationAim: SCNVector3? {
        if let aim = currentPlayerAim { return aim }
        guard allowsCueOnlyObservation, let cue = scene.cueBallNode, !cue.isHidden else { return nil }
        if let target = targetNode, !target.isHidden {
            let direction = SCNVector3(target.position.x - cue.position.x, 0, target.position.z - cue.position.z)
            if direction.length() > 0.0001 { return direction.normalized() }
        }
        if let aim = scene.cameraRig?.p01Snapshot?.shot.aim { return SCNVector3(aim) }
        return scene.cameraRig?.twoViewCurrentAim ?? SCNVector3(0, 0, -1)
    }
    var permitsFirstPersonAddress: Bool { currentPlayerAim != nil }
    var usesTeachingObjectObservation: Bool { false }
    var permitsTemporaryTopDown: Bool { true }
    var permitsTeachingPlayerView: Bool {
        guard let rig = scene.cameraRig else { return false }
        return !rig.p01ShotFrozen || rig.p01RollingShot != nil
    }
    func trainingObservedTopDown() {}
    func teachingTopDownDidEnd(contentChanged: Bool) {
        if teachingCameraDecision != nil { return }
        guard contentChanged, scene.cameraRig?.p01AnchoredTransitions == true else { return }
        selectionCameraChanged()
    }
    func configureTeachingCamera(policy: ShotCameraPolicy = .legacy) {
        scene.cameraRig?.configurePlayerCameraControls(daily: true, policy: policy,
                                                      anchoredP01Transitions: policy == .p01Replayable)
        scene.cameraRig?.setTwoViewViewingContext(UUID())
        scene.cameraRig?.onPlayerTransitionEnded = { [weak self] in self?.cameraTransitionBusy = false }
        scene.cameraRig?.onManualCameraControl = { [weak self] in
            self?.cameraTransitionBusy = false
            self?.teachingCameraDecision?.cancel()
            self?.teachingQuestionCameraEntry?.cancel()
        }
        if let entry = teachingQuestionCameraEntry {
            entry.selectionSubscription = scene.cameraRig?.p01ViewSelections.sink { [weak entry] in
                guard let entry, !entry.applying else { return }
                entry.cancel()
            }
        }
        if let decision = teachingCameraDecision {
            decision.selectionSubscription = scene.cameraRig?.p01ViewSelections.sink { [weak decision] in
                guard let decision, !decision.applying else { return }
                decision.cancel()
            }
        }
    }

    var isTeachingShotRolling: Bool { scene.cameraRig?.p01RollingShot != nil }

    func updateTeachingStrokeCamera(locked: Bool) {
        if locked { teachingCameraDecision?.cancel() }
        guard let rig = scene.cameraRig, rig.p01AnchoredTransitions else { return }
        rig.p01ShotFrozen = locked
        if !locked { presentTeachingQuestionCameraEntry() }
        guard !locked, rig.p01RollingShot != nil else { return }
        rig.endP01RollingShot()
        settleTeachingCamera(frameRecommendedTarget: false)
    }

    func beginTeachingRollingCamera(aim: SCNVector3, replaying: Bool, allowsReplayObservation: Bool = false,
                                     automaticPlan: ShotCameraTransitionPlan? = nil, waitsForSettlement: Bool = false) {
        guard (!replaying || allowsReplayObservation), let rig = scene.cameraRig, rig.p01ShotFrozen,
              let cue = scene.cueBallNode, !cue.isHidden else { return }
        rig.beginP01RollingShot(cue: cue.position, aim: aim, automaticPlan: replaying ? nil : automaticPlan,
                                waitsForSettlement: waitsForSettlement)
        // Contact does not change the page's playing phase. Notify the layout
        // so the camera buttons and scene can open only their observation path.
        if rig.p01RollingShot != nil { (objectWillChange as? ObservableObjectPublisher)?.send() }
    }

    func followTeachingAim(spinX: Double, spinY: Double, updateCue: () -> Void) {
        guard cameraMode == .perspective3D, let rig = scene.cameraRig,
              let cue = scene.cueBallNode, !cue.isHidden, let aim = currentPlayerAim else {
            updateCue()
            return
        }
        rig.followP01TableAim(cue: cue.position, aim: aim, fallbackStrike: {
            CueStroke.strikePosition(cue: cue.position, aim: aim, spinX: spinX, spinY: spinY)
        }, updateCue: updateCue)
    }

    func setCameraMode(_ mode: AngleTrainingScene.CameraMode) {
        guard !temporaryTopDownActive else { return }
        teachingCameraDecision?.cancel()
        let initializesSurface = mode == .perspective3D && !scene.hasPerspectiveView
        cameraMode = mode
        scene.setCameraMode(mode, animated: false, initializePerspective: {
            guard initializesSurface else { return false }
            // A question owns this entry. Deliver once after projection and write
            // admission, without an intervening overview cancelling that request.
            if self.teachingQuestionCameraEntry?.questionID != nil { return true }
            if self.usesTeachingObjectObservation, self.requestTeachingObjectObservation(animated: false) { return true }
            if self.requestPlayerView(.thirdPerson, animated: false, resetThirdPerson: true) || self.scene.cameraRig?.thirdPersonEntryAwaitsLayout == true { return true }
            self.requestSurfaceOverview()
            return true
        })
        teachingCameraProjectionDidChange()
        if mode != .perspective3D { teachingQuestionCameraEntry?.cancel() }
        else { presentTeachingQuestionCameraEntry() }
    }

    func refreshObservationCameraContext() {
        let cue = scene.cueBallNode.flatMap { $0.isHidden ? nil : $0.position }
        let target = targetNode.flatMap { $0.isHidden ? nil : $0.position }
        scene.cameraRig?.observationCandidates = [cue, target].compactMap { $0 }
        let pockets = AngleSceneCalculator.pocketMarkerPositions(surfaceY: scene.surfaceY)
        scene.cameraRig?.observationPocket = target != nil && pockets.indices.contains(selectedPocketIndex)
            ? (selectedPocketIndex, pockets[selectedPocketIndex]) : nil
    }

    @discardableResult
    func requestPlayerView(_ view: CameraRig.PlayerView, animated: Bool = true,
                           resetThirdPerson: Bool = false, turnPace: P01CameraMotion.TurnPace? = nil) -> Bool {
        let rig = scene.cameraRig
        guard cameraMode == .perspective3D, !temporaryTopDownActive else { return false }
        if let rig, rig.p01RollingShot != nil {
            return rig.selectP01RollingView(view == .firstPerson ? .firstPerson : .thirdPerson,
                animated: animated && !UIAccessibility.isReduceMotionEnabled, resetThirdPerson: resetThirdPerson)
        }
        guard permitsTeachingPlayerView, view != .firstPerson || permitsFirstPersonAddress,
              let cue = scene.cueBallNode, !cue.isHidden, let aim = teachingObservationAim else { return false }
        scene.discardSavedPerspectiveView()
        refreshObservationCameraContext()
        let duration: Float = animated ? (UIAccessibility.isReduceMotionEnabled ? 0.1 : 0.95) : 0
        let accepted = scene.cameraRig?.enterPlayerView(view, cue: cue.position, aim: aim,
            duration: duration, surfaceTravel: 0.5, resetThirdPerson: resetThirdPerson,
            strikeOverride: rig?.usesP01Camera == true && !permitsFirstPersonAddress ? cue.position : nil, turnPace: turnPace) == true
        cameraTransitionBusy = accepted && rig?.isTransitioning == true && rig?.usesP01Camera != true
        return accepted
    }

    @discardableResult
    func requestTeachingObjectObservation(animated: Bool = true) -> Bool {
        guard usesTeachingObjectObservation, cameraMode == .perspective3D, !temporaryTopDownActive,
              let rig = scene.cameraRig, let target = targetNode, !target.isHidden else { return false }
        scene.discardSavedPerspectiveView()
        refreshObservationCameraContext()
        return rig.observeP01Object(at: target.position, toward: rig.observationPocket?.1,
                                    animated: animated && !UIAccessibility.isReduceMotionEnabled)
            || rig.thirdPersonEntryAwaitsLayout
    }

    func requestSurfaceOverview() {
        guard cameraMode == .perspective3D, !temporaryTopDownActive, let rig = scene.cameraRig else { return }
        scene.discardSavedPerspectiveView()
        refreshObservationCameraContext()
        let aim = currentPlayerAim ?? (rig.usesP01Camera ? SCNVector3(0, 0, -1) : nil)
        let cue = scene.cueBallNode.flatMap { $0.isHidden ? nil : $0.position }
        let object = usesTeachingObjectObservation ? targetNode.flatMap { $0.isHidden ? nil : $0.position } : nil
        let anchor = cue ?? object ?? (rig.usesP01Camera ? SCNVector3(0, scene.surfaceY + AngleSceneCalculator.ballRadius, 0) : nil)
        cameraTransitionBusy = rig.enterMergedGlobal(aim: aim, cue: anchor)
            && rig.isTransitioning && !rig.usesP01Camera
    }

    func beginCameraObservation() {
        guard cameraMode == .perspective3D, !temporaryTopDownActive,
              let rig = scene.cameraRig, rig.usesTwoViewPoseControl else { return }
        if let shot = rig.p01RollingShot {
            rig.teachingRollingObservation = .held
            rig.prepareTemporaryObservation(cue: SCNVector3(shot.cue), aim: SCNVector3(shot.aim))
        } else if usesTeachingObjectObservation, let object = rig.p01Snapshot?.shot {
            rig.prepareTemporaryObservation(cue: SCNVector3(object.cue), aim: SCNVector3(object.aim))
        } else if let cue = scene.cueBallNode, let aim = teachingObservationAim, !cue.isHidden {
            refreshObservationCameraContext()
            rig.prepareTemporaryObservation(cue: cue.position, aim: aim)
        }
    }

    /// Finish against the settled board after recommendation and aim have both been published.
    func settleTeachingCamera(frameRecommendedTarget: Bool) {
        guard let rig = scene.cameraRig, rig.p01AnchoredTransitions,
              cameraMode == .perspective3D, !temporaryTopDownActive,
              let cue = scene.cueBallNode, !cue.isHidden else { return }
        if rig.teachingRollingObservation != .idle {
            rig.teachingRollingObservation = frameRecommendedTarget ? .frameTargetOnRelease : .settleCueOnRelease
            return
        }
        if frameRecommendedTarget, targetNode?.isHidden == false,
           requestPlayerView(.thirdPerson, resetThirdPerson: true, turnPace: .selection120) { return }
        rig.settleP01Cue(at: cue.position, preservingVisiblePose: true)
    }

    func endCameraObservation() {
        let pending = scene.cameraRig?.teachingRollingObservation
        scene.cameraRig?.teachingRollingObservation = .idle
        guard cameraMode == .perspective3D, !temporaryTopDownActive,
              let rig = scene.cameraRig, rig.usesTwoViewPoseControl else { return }
        let view = rig.twoViewMode
        rig.endTemporaryObservation()
        if pending == .settleCueOnRelease || pending == .frameTargetOnRelease {
            settleTeachingCamera(frameRecommendedTarget: pending == .frameTargetOnRelease)
        } else if view == .firstPerson, !rig.usesP01Camera { requestPlayerView(view) }
    }

    private var teachingCameraReference: TeachingTableCameraReference {
        let target = targetNode.flatMap { $0.isHidden ? nil : $0 }
        return TeachingTableCameraReference(
            cue: scene.cueBallNode.flatMap { $0.isHidden ? nil : $0.simdPosition },
            target: target.map(ObjectIdentifier.init), targetPosition: target?.simdPosition,
            pocket: selectedPocketIndex, aim: currentPlayerAim.map { SIMD3($0.x, $0.y, $0.z) },
            visibleObjectCount: scene.allBallNodes.values.filter { !$0.isHidden && $0 !== scene.cueBallNode }.count)
    }

    func beginTemporaryTopDown() {
        // Editing may start before a target/solution exists; the fallback sets only
        // the temporary table orientation and never creates a shot or changes aim.
        let aim = currentPlayerAim ?? SCNVector3(0, 0, -1)
        guard cameraMode == .perspective3D, !temporaryTopDownActive, permitsTemporaryTopDown,
              scene.cameraRig?.p01ShotFrozen != true,
              scene.cameraRig?.beginTemporaryTopDown(aim: aim) == true else { return }
        scene.teachingTopDownEntry = teachingCameraReference
        teachingCameraDecision?.temporaryEntry = teachingCameraDecisionInput
        teachingCameraDecision?.cancel()
        topDownSelectionChanged = false
        temporaryTopDownActive = true
        trainingObservedTopDown()
    }

    /// Lifecycle cancellation closes the overlay without treating edits as a new submission.
    func cancelTemporaryTopDown() {
        teachingCameraDecision?.cancel()
        teachingCameraDecision?.temporaryEntry = nil
        guard temporaryTopDownActive else { return }
        scene.cameraRig?.endTemporaryTopDown()
        temporaryTopDownActive = false
        scene.teachingTopDownEntry = nil
        topDownSelectionChanged = false
        refreshObservationCameraContext()
    }

    func endTemporaryTopDown() {
        guard temporaryTopDownActive else { return }
        scene.cameraRig?.endTemporaryTopDown()
        temporaryTopDownActive = false
        // Viewing alone restores the original pose. A board edit can establish a new legal reference.
        refreshObservationCameraContext()
        let changed: Bool
        if let decision = teachingCameraDecision {
            changed = decision.temporaryEntry != teachingCameraDecisionInput
            decision.temporaryEntry = nil
            if changed {
                commitTeachingCameraDecision(force: true, reason: .temporaryEdit)
                // DR-482: removing the final target still exposes the public cue-only view.
                if teachingCameraDecisionEnabled, teachingCueOnlyBoard {
                    selectionCameraChanged()
                }
            }
        } else {
            changed = topDownSelectionChanged && scene.teachingTopDownEntry != teachingCameraReference
        }
        scene.teachingTopDownEntry = nil
        teachingTopDownDidEnd(contentChanged: changed)
        topDownSelectionChanged = false
    }

    func selectionCameraChanged() {
        if teachingCameraDecision != nil, !teachingCueOnlyBoard {
            commitTeachingCameraDecision(); return
        }
        refreshObservationCameraContext()
        guard scene.cameraRig?.isHoldingP01CueDrag != true else { return }
        if temporaryTopDownActive { topDownSelectionChanged = true }
        else if cameraMode == .perspective3D {
            if usesTeachingObjectObservation {
                if !requestTeachingObjectObservation() { requestSurfaceOverview() }
            } else if teachingObservationAim != nil {
                requestPlayerView(.thirdPerson, resetThirdPerson: allowsCueOnlyObservation && currentPlayerAim == nil)
            }
            else { requestSurfaceOverview() }
        }
    }

}
