import Foundation
import SceneKit
import SwiftUI
import Combine

/// 走位编排器 ViewModel（ADR-P11-01 / ADR-P11-03 / ADR-P11-04）。
///
/// 复用 `AngleTrainingScene`（USDZ 真台 + 16 颗现成球节点）与 `AngleSceneView` 的拖球/点选交互。
/// 两种瞄准模式：
/// - **袋口模式**：选目标球 + 袋口，引擎闭环求瞄（进攻球）。
/// - **自由模式**：点击桌面/球/袋口设定瞄准方向，引擎直瞄真实模拟（安全球/推球/纯走位）。
///
/// 状态机（ADR-P11-04，连续击打模型）：击球后**桌面前进为新真相**——进袋球离场回库、
/// 母球停在走位终点，自动选中「距母球最近的目标球 + 距目标球最近的可进袋袋口」继续下一杆；
/// 「重打」才把桌面退回上一杆击打前。录制 = 开关：开启后每次击球自动记为一杆
/// （before + 意图 + after 的 JSON），停止后由 View 导出序列 JSON（离线脚本复现出视频/GIF）。
@MainActor
final class PositionPlayViewModel: ObservableObject {

    // MARK: - Daily table observation

    // Tag just this synchronous @Published emission. A second, nested change
    // must still reach the page. All ordinary model subscriptions remain intact.
    private var dailyAimUpdatePending = false

    func consumeDailyAimUpdate() -> Bool {
        guard dailyAimUpdatePending else { return false }
        dailyAimUpdatePending = false
        guard isAimTableDragging, !isAimWheelDragging, !isPowerDragging,
              aimMode == .free, cameraMode == .perspective3D,
              !isPlaying, !isBreakMode, !isSequenceMode, !temporaryTopDownActive,
              !practiceUsesPlanningRoles, scene.tablePreferencePage == .dailyClearance,
              let rig = scene.cameraRig, rig.playerView == .firstPerson, rig.p01AnchoredTransitions,
              !rig.observesCloth, !rig.overviewControlSelected, rig.p01RollingShot == nil,
              scene.tablePreferences?.enabled(.closeup) == false else { return false }
        #if DEBUG
        if Self.requiresFullAimUpdates { return false }
        #endif
        return true
    }

    #if DEBUG
    private static let requiresFullAimUpdates: Bool = {
        let args = ProcessInfo.processInfo.arguments
        return args.contains("-dailyLayout.probe") || args.contains("-v63.cameraDiagnostics")
    }()
    #endif

    // MARK: - Aim mode

    enum AimMode: String, CaseIterable {
        case pocket
        case free
    }

    // MARK: - Scene

    let scene: AngleTrainingScene

    init(trajectoryWidths: TrajectoryStyle.Widths = .legacyIllustration, liveEntry: Bool = false) {
        scene = liveEntry ? AngleTrainingScene.interactiveEntry() : AngleTrainingScene(trajectoryWidths: trajectoryWidths)
        derivedMemoryWarning = NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.discardCompletedPredictionStorage() }
    }
    private var derivedMemoryWarning: AnyCancellable?

    private func discardCompletedPredictionStorage() {
        #if DEBUG
        entryTiming["derivedMemoryPurges", default: 0] += 1
        #endif
        solvedShot?.presentation.discardDerivedStorage()
        livePreviewShot?.presentation.discardDerivedStorage()
        replayReturnSolvedShot?.presentation.discardDerivedStorage()
    }
    // Activated only by the multi-ball practice host.
    lazy var geometryReference = GeometricReferenceTool(scene: scene) { [weak self] in self?.objectWillChange.send() }
    func prepareGeometryReference() {
        guard !isPlaying, let cue = scene.cueBallNode, !cue.isHidden,
              let key = selectedTargetKey, let target = scene.allBallNodes[key], !target.isHidden,
              (0..<6).contains(selectedPocketIndex) else { return }
        geometryReference.update(identity: "multiBall", cue: cue.position, target: target.position,
                                 pocketIndex: selectedPocketIndex)
    }
    private var pocketMarkers: [SCNNode] = []
    private var trajectoryNodes: [SCNNode] = []
    /// 选中目标球的常驻选中环（独立于轨迹，feasible/computing 都显示）。
    private var selectionNodes: [SCNNode] = []

    // MARK: - Published board / selection

    /// 当前在桌球键（顺序：母球优先，目标球按号）。
    @Published private(set) var onTableKeys: [String] = []
    var isFormationEditing = false
    private(set) var customBallKeys: [String]?
    var availableBallKeys: [String] { customBallKeys ?? PositionPlayBall.allKeys }

    func configureCustomBalls(_ keys: [String]) {
        guard !isPlaying else { return }
        customBallKeys = [PositionPlayBall.cueKey] + keys.filter { PositionPlayBall.isInstance($0) }
        scene.configureBallInstances(keys)
        refreshOnTableKeys()
    }

    /// An explicit user edit starts a new shot history; automatic scratch return does not call this.
    func invalidateEditedShotHistory() {
        guard !isPlaying else { return }
        invalidatePendingPredict()
        lastShot = nil; lastShotSelection = nil; lastShotBeforePoses = nil
        lastPlaybackContext = nil; canReplay = false; canPlayback = false
        lastShotBeforeRails = PocketRailSnapshot()
        scene.railInventory.clear()
    }
    @Published private(set) var selectedTargetKey: String? {
        didSet {
            if oldValue != selectedTargetKey { refreshSelectionRing() }
            updatePocketHighlights()
        }
    }
    @Published var selectedPocketIndex: Int = -1 { didSet { updatePocketHighlights() } }
    /// v23 W3：近区 ∧ 正在改瞄准时非 nil → 显示瞄准特写（自由模式）。
    @Published private(set) var closeupSnapshot: AimCloseupSnapshot? {
        willSet { dailyAimUpdatePending = true }
        didSet { dailyAimUpdatePending = false }
    }

    /// 球库展示序（#1/#2）：在库球按固定顺序（母球、1…15）排列；
    /// 球上桌即从中消失、后续球补位（向上/向左流动），回库时按号序插回。
    var paletteKeys: [String] {
        availableBallKeys.filter { !onTableKeys.contains($0) }
    }

    @Published private(set) var cameraTransitionBusy = false
    @Published private(set) var temporaryTopDownActive = false
    @Published private(set) var topDownContentRevision = 0
    private var topDownEntrySelection: (target: String?, pocket: Int, cue: SCNVector3)?
    private var topDownDecisionInput: TeachingCameraDecisionInput?
    private var dragDecisionInput: TeachingCameraDecisionInput?
    private(set) var cameraDecisionSubmissionCount = 0
    private(set) var lastCameraDecisionReason: TeachingCameraDecisionState.Reason?
    private var cameraDecisionActionDepth = 0
    private var lastCameraDecisionInput: TeachingCameraDecisionInput?
    var practiceCameraDecisionChoices: (() -> [String])?
    var practiceCameraDecisionReady: (() -> Bool)?
    enum ObservationShot: Equatable {
        case hold, recommendation, assigned(String)
    }
    var nextObservationShot: (() -> ObservationShot)?
    private var settlingObservation = false
    private var deferredObservationTarget: String?

    func didObserveCloth() {
        deferredObservationTarget = nil
        if canObserveRollingShot { observedRollingShot = true }
        p01TargetCameraSelection = nil
    }

    /// A host may reuse selection actions while advancing a plan. Wait until the
    /// rules and those actions finish before resolving a single camera destination.
    private func finishClothObservation() {
        settlingObservation = false
        guard let rig = p01SelectionCamera, rig.observesCloth, !isGuidedTryout,
              let cue = scene.cueBallNode, !cue.isHidden else { return }
        let key: String
        switch nextObservationShot?() ?? .recommendation {
        case .hold: return
        case .assigned(let assigned): key = assigned
        case .recommendation:
            guard automaticRecommendationEnabled, !practiceRequiresExplicitAim,
                  let recommended = selectedTargetKey,
                  preferredAimMode == .free || selectedPocketIndex >= 0 else { return }
            key = recommended
        }
        let keys = Set(onTableKeys.filter { !PositionPlayBall.isCue($0) })
        guard keys.contains(key), legalAimTargets?(keys).contains(key) != false,
              let node = scene.allBallNodes[key], !node.isHidden,
              let bearing = p01Bearing(from: cue.position, toward: node.position) else { return }
        if holdingRollingCamera {
            deferredObservationTarget = key
            return
        }
        // Use the same resolved shaft and tip as the third-person button. A bearing
        // is needed only for a role that has no current shot of its own yet.
        let aim: SCNVector3? = selectedTargetKey == key && currentPlayerAim != nil ? nil : bearing
        p01TargetCameraSelection = nil
        if requestPlayerView(.thirdPerson, aimOverride: aim, resetThirdPerson: true, turnPace: .selection120),
           aimMode == .pocket, selectedTargetKey == key, currentPlayerAim == nil {
            p01TargetCameraSelection = .init(target: key, cameraRevision: rig.twoViewRequestRevision,
                returnToThirdPerson: true, decisionInput: cameraDecisionInput)
        }
    }

    var cameraDecisionInput: TeachingCameraDecisionInput {
        TeachingCameraDecisionInput(scene: scene, choices: [selectedTargetKey ?? "", String(selectedPocketIndex),
            preferredAimMode.rawValue, aimMode.rawValue, practiceLockedTarget ?? "",
            String(practiceLockedPocket ?? -1), String(continuationPocketIndex ?? -1)]
            + (practiceCameraDecisionChoices?() ?? []))
    }

    /// Called only at an explicit completed choice/edit, never from prediction delivery.
    func commitCameraDecision(from before: TeachingCameraDecisionInput, force: Bool = false,
                              reason: TeachingCameraDecisionState.Reason = .selection) {
        guard !settlingObservation else { return }
        let input = cameraDecisionInput
        guard force || (input != before && input != lastCameraDecisionInput) else { return }
        guard !authoringSuspended, !isPlaying, let rig = p01SelectionCamera else { return }
        lastCameraDecisionInput = input
        p01TargetCameraSelection = nil
        guard practiceCameraDecisionReady?() != false,
              aimMode == .free || selectedTargetKey != nil,
              let cue = scene.cueBallNode, !cue.isHidden else { return }
        let target = selectedTargetKey.flatMap { scene.allBallNodes[$0] }.flatMap { $0.isHidden ? nil : $0 }
        let resolved = !isComputing ? currentSolvedShotForDisplay.flatMap {
            $0.prediction.feasible ? $0.prediction.cueStrikeDirection : nil
        } : nil
        let aim = resolved ?? (aimMode == .free ? freeAimDir : target.flatMap { p01Bearing(from: cue.position, toward: $0.position) })
        guard let aim, requestPlayerView(.thirdPerson, aimOverride: aim, resetThirdPerson: true,
                                        turnPace: .selection120) else { return }
        cameraDecisionSubmissionCount += 1
        lastCameraDecisionReason = reason
        if aimMode == .pocket, let key = selectedTargetKey, resolved == nil {
            p01TargetCameraSelection = .init(target: key, cameraRevision: rig.twoViewRequestRevision,
                returnToThirdPerson: true, decisionInput: input)
        }
    }

    private var mergedEditNeedsCamera = false
    private var surfaceSelectionNeedsCamera = false
    private var pendingCameraTarget: String?
    private var pendingTwoViewSelection: (target: String, pocket: Int, context: UUID)?
    private struct P01TargetCameraSelection {
        let target: String
        let cameraRevision: UInt64
        var preservesVisiblePose = false
        var needsAlignment = true
        var returnToThirdPerson = false
        var decisionInput: TeachingCameraDecisionInput?
    }
    private var p01TargetCameraSelection: P01TargetCameraSelection?
    #if DEBUG
    private(set) var twoViewAutomaticThirdPersonEntryCount = 0
    #endif
    private var holdingRollingCamera = false
    private var observedRollingShot = false
    var canObserveRollingShot: Bool { isPlaying && scene.cameraRig?.p01RollingShot != nil }
    var pocketPreviewLine: PocketPreviewLine? {
        guard cameraMode == .perspective3D, !temporaryTopDownActive, !isBreakMode,
              !isPlaying, !shotControlsBusy, replayReturnContext == nil, sequencePlayState == .idle,
              bankAlternatives.isEmpty,
              let key = selectedTargetKey, !PositionPlayBall.isCue(key), onTableKeys.contains(key) else { return nil }
        if isSequenceMode {
            guard sequenceSteps.indices.contains(sequenceStepIndex), !sequenceStepUnavailable,
                  !sequenceFinished, solvedShot != nil else { return nil }
            let step = sequenceSteps[sequenceStepIndex].shot
            guard !step.isFree, step.targetKey == key, ShotIntent.pocketIndex(for: step.pocket) == selectedPocketIndex else { return nil }
        }
        if let solvedShot, solvedShot.shot.targetKey == key, solvedShot.prediction.hasCombinationRoute { return nil }
        return .init(node: scene.allBallNodes[key], pocketIndex: selectedPocketIndex)
    }

    func beginPocketPreview(_ line: PocketPreviewLine) -> Bool {
        guard line == pocketPreviewLine, let key = selectedTargetKey, let rig = scene.cameraRig,
              rig.playerView != .firstPerson || playerCameraButtonsEnabled else { return false }
        let target = SCNVector3(line.ball)
        let index = line.pocketIndex
        let point: SCNVector3
        if aimMode == .free {
            point = AngleSceneCalculator.pocketPositions(surfaceY: surfaceY)[index]
        } else if isSequenceMode, let aim = sequenceSteps[sequenceStepIndex].shot.pocketAim {
            point = PositionPlayShotSolver.scenePoint(aim, surfaceY: surfaceY)
        } else {
            let candidate = usesShotComfortRanking ? dailyCandidates(keys: [key]).first { $0.pocketIndex == index } : nil
            point = candidate?.aim ?? AngleSceneCalculator.effectivePocketAimPoint(
                targetBall: target, pocketIndex: index, surfaceY: surfaceY)
        }
        return rig.beginPocketPreview(target: target, pocket: point)
    }


    var playerCameraButtonsEnabled: Bool {
        canObserveRollingShot || (!isPlaying && !shotControlsBusy && playerViewDirection != nil)
    }
    private var shotCameraRequestRevision: UInt64?

    private func cancelPendingSelectionCamera() {
        pendingP01ReplayView = nil
        mergedEditNeedsCamera = false
        surfaceSelectionNeedsCamera = false
        pendingCameraTarget = nil
        pendingTwoViewSelection = nil
    }

    /// Selection is the event; ordinary prediction updates never create camera requests.
    private func queueSelectionCamera() {
        if scene.cameraRig?.usesSurfaceCamera == true {
            requestSurfaceSelectionCamera()
            return
        }
        guard cameraMode == .perspective3D, !isPlaying, !isBreakMode, !isSequenceMode,
              scene.cameraRig?.usesTwoViewCameraControls == true,
              aimMode == .pocket, let target = selectedTargetKey, selectedPocketIndex >= 0 else {
            return
        }
        pendingCameraTarget = target
        pendingTwoViewSelection = (target, selectedPocketIndex, strokeGeneration)
    }

    /// Framing follows the selected geometric aim, independent of pot feasibility/solver timing.
    private func requestSurfaceSelectionCamera() {
        guard cameraMode == .perspective3D, !isPlaying, !isBreakMode, !isSequenceMode,
              let cue = scene.cueBallNode, !cue.isHidden else { return }
        surfaceSelectionNeedsCamera = true
        guard !temporaryTopDownActive else { return }
        let aim: SCNVector3?
        if aimMode == .free { aim = freeAimDir }
        else if let key = selectedTargetKey, let target = scene.allBallNodes[key], !target.isHidden,
                let candidate = dailyCandidates(keys: [key]).first(where: { $0.pocketIndex == selectedPocketIndex }) {
            let ghost = AngleSceneCalculator.ghostBallPosition(targetBall: target.position,
                pocket: candidate.aim, ballRadius: AngleSceneCalculator.ballRadius)
            let delta = SCNVector3(ghost.x - cue.position.x, 0, ghost.z - cue.position.z)
            aim = delta.length() > 0.000001 ? delta.normalized() : nil
        } else { aim = nil }
        guard let aim else { return }
        let revision = scene.cameraRig?.twoViewRequestRevision
        requestPlayerView(.thirdPerson, aimOverride: aim)
        #if DEBUG
        if scene.cameraRig?.twoViewRequestRevision != revision { twoViewAutomaticThirdPersonEntryCount += 1 }
        #endif
    }

    private func enterPendingSelectionCamera() {
        guard let request = pendingTwoViewSelection else { return }
        guard request.target == selectedTargetKey, request.pocket == selectedPocketIndex,
              request.context == strokeGeneration else {
            cancelPendingSelectionCamera()
            return
        }
        guard !isComputing, !isPlaying, !temporaryTopDownActive,
              cameraMode == .perspective3D, solvedShot?.shot.targetKey == request.target,
              solvedShot?.shot.pocket == ShotIntent.pocketId(for: request.pocket),
              isFeasible, let rig = scene.cameraRig else { return }
        let revision = rig.twoViewRequestRevision
        requestPlayerView(rig.usesP01Camera ? rig.twoViewMode : .thirdPerson)
        #if DEBUG
        if rig.twoViewRequestRevision != revision { twoViewAutomaticThirdPersonEntryCount += 1 }
        #endif
    }

    func enablePlayerCameraControls(policy: ShotCameraPolicy = .legacy) {
        scene.cameraRig?.configurePlayerCameraControls(daily: scene.usesDailyPerspective, policy: policy,
                                                       anchoredP01Transitions: policy == .p01Replayable)
        scene.cameraRig?.setTwoViewViewingContext(strokeGeneration)
        scene.cameraRig?.onPlayerTransitionEnded = { [weak self] in
            if self?.cameraTransitionBusy == true { self?.cameraTransitionBusy = false }
        }
        scene.cameraRig?.onManualCameraControl = { [weak self] in
            self?.cancelPendingSelectionCamera()
            if self?.holdingRollingCamera != true { self?.p01TargetCameraSelection?.preservesVisiblePose = true }
            self?.cameraTransitionBusy = false
        }
    }

    var currentPlayerAim: SCNVector3? {
        if let breakAim = breakRunner?.aimDir { return breakAim }
        if aimMode == .free { return freeAimDir }
        if scene.cameraRig?.p01AnchoredTransitions == true {
            guard !isComputing, let solved = currentSolvedShotForDisplay, solved.prediction.feasible else { return nil }
            return solved.prediction.cueStrikeDirection
        }
        return solvedShot?.prediction.cueStrikeDirection
    }

    /// Keep camera controls usable while the player is still choosing a ball and pocket.
    var playerViewDirection: SCNVector3? {
        if isGuidedTryout && isSequenceMode, let guidedShotView { return guidedShotView.aim }
        if let rig = scene.cameraRig, rig.p01AnchoredTransitions, !isBreakMode, !isSequenceMode,
           let cue = scene.cueBallNode, !cue.isHidden {
            if aimMode == .pocket, let currentPlayerAim { return currentPlayerAim }
            if aimMode == .pocket,
               let target = selectedTargetKey.flatMap({ scene.allBallNodes[$0] }), !target.isHidden,
               let direction = p01Bearing(from: cue.position, toward: target.position) { return direction }
            return currentPlayerAim ?? rig.twoViewCurrentAim ?? SCNVector3(0, 0, -1)
        }
        if let currentPlayerAim { return currentPlayerAim }
        guard !automaticRecommendationEnabled, !practiceRequiresExplicitAim,
              scene.cueBallNode?.isHidden == false else { return nil }
        return freeAimDir ?? lastAimDirection ?? SCNVector3(0, 0, -1)
    }

    func nudgeThirdPersonAim(byDegrees delta: Float) {
        guard !isPlaying, !temporaryTopDownActive,
              let rig = scene.cameraRig, rig.usesSimpleCueCamera, !rig.mergedGlobalActive, rig.twoViewMode == .thirdPerson else { return }
        cancelPendingSelectionCamera()
        if let runner = breakRunner { runner.nudgeAim(byDegrees: delta) }
        else { nudgeFreeAim(byDegrees: delta) }
        guard let cue = scene.cueBallNode, let aim = currentPlayerAim else { return }
        // A temporarily blocked shaft must not prevent the user turning away from the obstruction.
        rig.followSimpleAim(cue: cue.position,
            strike: CueStroke.strikePosition(cue: cue.position, aim: aim, spinX: spinX, spinY: spinY), aim: aim)
    }

    func beginCameraObservation() {
        if let rig = scene.cameraRig, let shot = rig.p01RollingShot {
            holdingRollingCamera = true
            observedRollingShot = true
            rig.prepareTemporaryObservation(cue: SCNVector3(shot.cue), aim: SCNVector3(shot.aim))
            return
        }
        guard cameraMode == .perspective3D, !isPlaying, !temporaryTopDownActive,
              let rig = scene.cameraRig, rig.usesTwoViewPoseControl,
              let cue = scene.cueBallNode, !cue.isHidden, let aim = playerViewDirection else { return }
        refreshObservationCameraContext()
        rig.prepareTemporaryObservation(cue: cue.position, aim: aim)
    }

    func endCameraObservation() {
        if holdingRollingCamera {
            holdingRollingCamera = false
            guard let rig = scene.cameraRig else { return }
            rig.endTemporaryObservation()
            if !isPlaying {
                rig.endP01RollingShot()
                rig.p01ShotFrozen = false
                let nextSelection = p01TargetCameraSelection
                settleP01CameraOnCurrentCue(preservingVisiblePose: true)
                if let target = deferredObservationTarget {
                    deferredObservationTarget = nil
                    if selectedTargetKey == target || nextObservationShot?() == .assigned(target) {
                        finishClothObservation()
                    }
                    return
                }
                if let request = nextSelection, request.target == selectedTargetKey {
                    p01TargetCameraSelection = .init(target: request.target, cameraRevision: rig.twoViewRequestRevision,
                                    returnToThirdPerson: request.returnToThirdPerson)
                    if let solved = currentSolvedShotForDisplay {
                        updateCueStickAiming(solved.prediction, resolvingSelection: true)
                    }
                }
            }
            return
        }
        guard cameraMode == .perspective3D, !isPlaying, !temporaryTopDownActive,
              let rig = scene.cameraRig, rig.usesTwoViewPoseControl else { return }
        let view = rig.twoViewMode
        rig.endTemporaryObservation()
        // Third-person observation persists. Only first-person head turns return to
        // the latest shot direction; recompute it instead of restoring a stale aim.
        if view == .firstPerson, !rig.usesP01Camera { requestPlayerView(view) }
    }

    func beginTemporaryTopDown() {
        guard cameraMode == .perspective3D, !isPlaying, !temporaryTopDownActive,
              let aim = playerViewDirection, let rig = scene.cameraRig,
              rig.beginTemporaryTopDown(aim: aim) else { return }
        if rig.usesMergedCamera {
            cancelPendingSelectionCamera()
            p01TargetCameraSelection = nil
            topDownDecisionInput = cameraDecisionInput
            topDownEntrySelection = (selectedTargetKey, selectedPocketIndex, scene.cueBallNode?.position ?? SCNVector3Zero)
        }
        temporaryTopDownActive = true
    }

    func cancelTemporaryTopDown() {
        guard scene.cameraRig?.usesP01Camera == true else { endTemporaryTopDown(); return }
        topDownDecisionInput = nil; topDownEntrySelection = nil; dragDecisionInput = nil
        cancelPendingSelectionCamera(); p01TargetCameraSelection = nil
        guard temporaryTopDownActive else { return }
        scene.cameraRig?.endTemporaryTopDown()
        temporaryTopDownActive = false
    }

    func endTemporaryTopDown() {
        guard temporaryTopDownActive else { return }
        scene.cameraRig?.endTemporaryTopDown()
        temporaryTopDownActive = false
        if scene.cameraRig?.usesP01Camera == true, !isBreakMode, !isSequenceMode, !isFormationEditing,
           let entry = topDownDecisionInput {
            topDownDecisionInput = nil
            topDownEntrySelection = nil
            cancelPendingSelectionCamera()
            commitCameraDecision(from: entry, reason: .temporaryEdit)
            if cameraDecisionInput != entry, !authoringSuspended { recompute() }
            return
        }
        topDownDecisionInput = nil
        if scene.cameraRig?.usesMergedCamera == true, let entry = topDownEntrySelection {
            topDownEntrySelection = nil
            let cue = scene.cueBallNode?.position ?? SCNVector3Zero
            let changed = surfaceSelectionNeedsCamera || entry.target != selectedTargetKey || entry.pocket != selectedPocketIndex
                || (cue - entry.cue).length() > 0.00001
            cancelPendingSelectionCamera()
            if changed {
                if isBreakMode { requestPlayerView(.thirdPerson) }
                else if scene.cameraRig?.usesSurfaceCamera == true { requestSurfaceSelectionCamera() }
                else if scene.cameraRig?.usesP01Camera == true {
                    queueSelectionCamera()
                    if aimMode == .free { _ = requestPlayerView(scene.cameraRig?.twoViewMode ?? .thirdPerson) }
                    recompute()
                }
                else { mergedEditNeedsCamera = true; recompute() }
            }
            return
        }
        if cameraMode == .perspective3D, !isPlaying { enterPendingSelectionCamera() }
    }

    func requestSurfaceOverview() {
        if canObserveRollingShot, let rig = scene.cameraRig {
            if rig.selectP01RollingView(.overview, animated: !UIAccessibility.isReduceMotionEnabled) { observedRollingShot = true }
            return
        }
        guard cameraMode == .perspective3D, !isPlaying, !temporaryTopDownActive,
              let rig = scene.cameraRig, rig.usesSurfaceCamera || rig.usesP01Camera else { return }
        p01TargetCameraSelection?.preservesVisiblePose = true
        cancelPendingSelectionCamera()
        scene.discardSavedPerspectiveView()
        refreshObservationCameraContext()
        cameraTransitionBusy = rig.enterMergedGlobal(aim: currentPlayerAim, cue: scene.cueBallNode?.position)
            && rig.isTransitioning && !rig.usesP01Camera
    }

    @discardableResult
    func requestPlayerView(_ view: CameraRig.PlayerView, focusTarget: Bool = false,
                           aimOverride: SCNVector3? = nil, animated: Bool = true, resetThirdPerson: Bool = false,
                           turnPace: P01CameraMotion.TurnPace? = nil) -> Bool {
        if canObserveRollingShot, let rig = scene.cameraRig {
            let accepted = rig.selectP01RollingView(view == .firstPerson ? .firstPerson : .thirdPerson,
                animated: animated && !UIAccessibility.isReduceMotionEnabled, resetThirdPerson: resetThirdPerson)
            if accepted { observedRollingShot = true }
            return accepted
        }
        guard cameraMode == .perspective3D, !isPlaying, !temporaryTopDownActive,
              let cue = scene.cueBallNode, !cue.isHidden, let aim = aimOverride ?? playerViewDirection else { return false }
        cancelPendingSelectionCamera()
        scene.discardSavedPerspectiveView()
        refreshObservationCameraContext()
        // Surface entries use their speed clock; this duration remains for legacy cameras.
        let duration: Float = animated ? (UIAccessibility.isReduceMotionEnabled ? 0.1 : 0.95) : 0
        let target = focusTarget ? selectedTargetKey.flatMap { scene.allBallNodes[$0]?.position } : nil
        let needsGeometricStrike = scene.cameraRig?.p01AnchoredTransitions == true && !isBreakMode
            && ((aimMode == .pocket && currentPlayerAim == nil) || aimOverride != nil)
        let geometricStrike = needsGeometricStrike ? CueStroke.strikePosition(cue: cue.position, aim: aim, spinX: spinX, spinY: spinY) : nil
        let addressOverride: P01CameraMotion.Shot?
        if let geometricStrike, view == .firstPerson {
            // A pending selection has no visible cue. Prefer its own resolved shaft
            // when available. Otherwise keep the viewing bearing and clear the rail
            // independently of physical strike permission.
            let pose = scene.cueStrikeAccess(aim: aim)?.resolvedPose(spinX: spinX, spinY: spinY)
            addressOverride = .init(cue: SIMD3<Float>(cue.position), strike: SIMD3<Float>(pose?.pivot ?? geometricStrike),
                                    aim: SIMD3<Float>(aim), elevation: pose?.elevation ?? CueStick.minElevationRadians,
                                    addressButtOffset: scene.cueStick?.addressButtOffset(tipInset: pose?.inset ?? 0),
                                    observationOnlyAddress: pose == nil ? true : nil)
        } else {
            addressOverride = nil
        }
        let accepted = scene.cameraRig?.enterPlayerView(view, cue: cue.position, aim: aim,
            duration: duration, focus: target, surfaceTravel: isBreakMode ? 1 : 0.5, resetThirdPerson: resetThirdPerson,
            strikeOverride: geometricStrike,
            addressOverride: addressOverride, turnPace: turnPace) == true
        if accepted { p01TargetCameraSelection?.preservesVisiblePose = true }
        if accepted, p01TargetCameraSelection?.needsAlignment == false { p01TargetCameraSelection = nil }
        cameraTransitionBusy = accepted && scene.cameraRig?.isTransitioning == true && scene.cameraRig?.usesP01Camera != true
        return accepted
    }

    /// Publish one current shot context before either a button or cue contact requests a camera.
    private func refreshObservationCameraContext() {
        let cue = scene.cueBallNode.flatMap { $0.isHidden ? nil : $0.position }
        let target = !isBreakMode && aimMode == .pocket
            ? selectedTargetKey.flatMap { scene.allBallNodes[$0] }.flatMap { $0.isHidden ? nil : $0.position }
            : nil
        scene.cameraRig?.observationCandidates = [cue, target].compactMap { $0 }
        let pockets = AngleSceneCalculator.pocketMarkerPositions(surfaceY: surfaceY)
        scene.cameraRig?.observationPocket = target != nil && pockets.indices.contains(selectedPocketIndex)
            ? (selectedPocketIndex, pockets[selectedPocketIndex]) : nil
    }

    /// Hosts opt in to rule-aware selection; nil keeps unrestricted editor behavior.
    var legalAimTargets: ((Set<String>) -> Set<String>)?
    var usesAutomaticPocketFallback = false
    /// Opt-in initial direct-shot ranking; legalAimTargets owns game/sequence restrictions.
    var usesShotComfortRanking = false
    var usesAttackRecommendations = false
    /// Daily-clearance trial: continuous full-physics previews for power/aim input.
    var usesContinuousTrajectoryPreview = false
    @Published private(set) var isAimWheelDragging = false
    private var p01AimSolvePending = false
    private var livePreviewActive = false
    private var livePreviewContext: TeachingCameraDecisionInput?
    private var livePreviewEpoch = 0
    private var livePreviewWork: DispatchWorkItem?
    private var livePreviewLastStart: CFTimeInterval = 0
    private(set) var livePreviewShot: SolvedShot?
    #if DEBUG
    /// Controlled latency for exercising input faster than real physics delivery.
    var previewSolveDelayForTesting: TimeInterval = 0
    #endif
    /// A presentation budget, not a physics precision or simulation-time limit.
    /// 24 Hz keeps continuous previews visually fluid while single-flight coalescing
    /// still prevents a slow solve from creating a backlog.
    private static let livePreviewInterval: TimeInterval = 1.0 / 24.0
    var automaticRecommendationEnabled = true
    var hasRuleDefinedTargets = false
    private var selectionSource: AimSelectionSource = .automatic
    private var dailyManualSelection = false

    func setAutomaticRecommendation(_ enabled: Bool) {
        guard enabled != automaticRecommendationEnabled else { return }
        automaticRecommendationEnabled = enabled
        guard !practiceRequiresExplicitAim, !isSequenceMode, !isBreakMode else { return }
        cancelPendingSelectionCamera()
        p01TargetCameraSelection = nil
        pendingAutomaticPocketFeedback = false
        scene.cancelPocketSelectionFeedback()
        selectionChangeDepth += 1
        defer { selectionChangeDepth -= 1; recompute() }
        if !enabled {
            retainManualAim()
        } else if selectedTargetKey == nil {
            autoSelectTarget()
        } else if selectedPocketIndex < 0, preferredAimMode == .pocket {
            selectBestPocket()
        }
    }

    private func retainManualAim() {
        let balls = Set(onTableKeys.filter { !PositionPlayBall.isCue($0) })
        let legal = legalAimTargets?(balls) ?? balls
        if selectionSource == .automatic || selectedTargetKey.map(legal.contains) != true {
            selectionSource = .automatic
            selectedTargetKey = hasRuleDefinedTargets && legal.count == 1 ? legal.first : nil
        }
        if selectionSource != .manualPair {
            selectedPocketIndex = -1
            if temporaryFreeReason != nil {
                temporaryFreeReason = nil
                aimMode = preferredAimMode
            }
        }
        dailyManualSelection = selectionSource != .automatic
    }

    func selectDefaultPair(target: String, pocket: Int) {
        guard automaticRecommendationEnabled else { return }
        guard selectTarget(key: target) else { return }
        selectPocket(at: pocket)
        selectionSource = .automatic
    }

    private var selectionChangeDepth = 0
    private var pendingAutomaticPocketFeedback = false
    var onAimModeNotice: ((String) -> Void)?
    /// A rejected straight route needs an explanation even on pages that omit
    /// redundant explicit-mode and manual-adjustment announcements.
    var onAutomaticPocketFallback: ((String) -> Void)?
    var onAimSelectionNotice: ((String) -> Void)?
    @Published private(set) var preferredAimMode: AimMode = .pocket
    @Published private(set) var temporaryFreeReason: String?

    func refreshLegalAimSelection(keepingCameraContext: Bool = false) {
        guard !isPlaying, !isBreakMode, !isSequenceMode else { return }
        if dailyManualSelection, let key = selectedTargetKey,
           (legalAimTargets?(Set(onTableKeys)) ?? Set(onTableKeys)).contains(key) { return }
        autoSelectTarget(keepingCameraContext: keepingCameraContext)
        if keepingCameraContext { frameP01AutomaticSelection() }
        recompute()
    }

    private func enterTemporaryFree(_ reason: String, preservesSolvedDirection: Bool = false, automatic: Bool = true) {
        if preservesSolvedDirection {
            // The visible geometric address may already belong to a newer target
            // while the previous physical prediction is still in flight.
            if let lastAimDirection { freeAimDir = lastAimDirection }
            else if let solved = solvedShot, !solved.shot.isFree { freeAimDir = solved.prediction.cueStrikeDirection }
        }
        let changed = aimMode != .free || temporaryFreeReason != reason
        temporaryFreeReason = reason
        aimMode = .free
        if changed {
            onAimModeNotice?(reason)
            if automatic { onAutomaticPocketFallback?(reason) }
        }
    }

    /// 瞄准模式。切换时重算。
    @Published var aimMode: AimMode = .pocket {
        didSet {
            updatePocketHighlights()
            guard oldValue != aimMode, !isPlaying else { return }
            if aimMode == .free, freeAimDir == nil { freeAimDir = defaultFreeAim() }
            updatePocketHighlights()
            refreshSelectionRing()
            if selectionChangeDepth == 0 { recompute() }
        }
    }
    /// 自由模式瞄准方向（场景 XZ 单位向量）。
    @Published private(set) var freeAimDir: SCNVector3? {
        willSet { dailyAimUpdatePending = true }
        didSet { dailyAimUpdatePending = false }
    }

    /// 进袋 ⇄ 自由 单按钮切换（条 15.2/15.3）：切自由时保留进袋模式下的瞄准方向
    /// （母球→假想球），而非退回默认瞄准。
    func toggleAimMode() {
        setPreferredAimMode(aimMode == .pocket ? .free : .pocket)
    }

    /// Explicit mode controls change preference even when already temporarily free.
    func setPreferredAimMode(_ mode: AimMode) {
        guard !isPlaying else { return }
        p01TargetCameraSelection = nil
        let previousSelection = selectionSnapshot
        defer { invalidateTwoViewContextForSelection(from: previousSelection) }
        scene.cancelPocketSelectionFeedback()
        selectionChangeDepth += 1
        defer { selectionChangeDepth -= 1; recompute() }
        if mode == .free {
            if let lastAimDirection { freeAimDir = lastAimDirection }
            else if let solved = solvedShot, !solved.shot.isFree { freeAimDir = solved.prediction.cueStrikeDirection }
            preferredAimMode = .free
            temporaryFreeReason = nil
            aimMode = .free
            onAimModeNotice?("自由模式")
        } else {
            preferredAimMode = .pocket
            temporaryFreeReason = nil
            aimMode = .pocket
            if usesAttackRecommendations, !dailyManualSelection {
                autoSelectTarget()
            } else {
                selectBestPocket()
            }
            if aimMode == .pocket { onAimModeNotice?("进袋模式") }
        }
    }

    /// 自由模式首碰预览（P18 B2 T-P18-06/08，纯几何、主线程逐帧）：
    /// 沿瞄准射线的第一颗被碰球 + 假想球 + 切球角。
    /// nil = 当前方向打不到任何球（空杆 / 直奔库边）。
    @Published private(set) var freeAimContact: AngleSceneCalculator.FreeAimContact? {
        willSet { dailyAimUpdatePending = true }
        didSet { dailyAimUpdatePending = false }
    }

    func aimSelectionLabel(orientation: PocketDisplay.Orientation) -> String {
        guard aimMode == .pocket else { return "自由" }
        guard let key = selectedTargetKey else { return "进袋 · 请选择目标球" }
        guard selectedPocketIndex >= 0 else { return "进袋 · 请选择袋口" }
        let number = key.trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        return "进袋 · \(number)号球 → \(PocketDisplay.name(index: selectedPocketIndex, orientation: orientation))"
    }

    // MARK: - Published shot params

    /// Continuous-play pages start each new shot at the shared default speed.
    var resetsVelocityAfterShot = false

    /// Continuous cue speed (m/s), initialized from the shared default.
    @Published var velocity: Double = ShotTuning.defaultVelocity { didSet { if oldValue != velocity { onParamEdited() } } }
    /// 打点（接触点偏移/R）：spinX +左/−右、spinY +高/−低。
    @Published var spinX: Double = 0 { didSet { if oldValue != spinX { onParamEdited() } } }
    @Published var spinY: Double = 0 { didSet { if oldValue != spinY { onParamEdited() } } }

    private var correctingCueSpin = false
    private var batchingSpinUpdate = false

    private func onParamEdited(continuousPreview: Bool = false) {
        guard !batchingSpinUpdate, !correctingCueSpin, !isPlaying, !isPresentingBankAlternative else { return }
        recompute(interactive: isPowerDragging,
                  debounceInterval: isPowerDragging ? Self.powerPreviewIdleInterval : nil,
                  continuousPreview: usesContinuousTrajectoryPreview && (isPowerDragging || continuousPreview))
    }

    /// Commit a pad sample (drag, nudge, or reset) once, with both axes present.
    func updateSpin(x: Double, y: Double) {
        guard x.isFinite, y.isFinite, spinX != x || spinY != y else { return }
        batchingSpinUpdate = true
        spinX = x
        spinY = y
        batchingSpinUpdate = false
        onParamEdited(continuousPreview: true)
    }

    static let powerPreviewIdleInterval: TimeInterval = 0.18
    @Published private(set) var isPowerDragging = false
    /// Kept for callers displaying legacy pending state; adjustment never queues a shot.
    let powerReleasePending = false

    func beginPowerDrag() {
        cancelPowerRelease()
        guard !isPlaying, !isSequenceMode, !isBreakMode else { return }
        scene.cancelPocketSelectionFeedback()
        isPowerDragging = true
    }

    func cancelPowerRelease() {
        isPowerDragging = false
    }

    /// Releasing the power control updates the preview only. A shot requires play().
    func endPowerDrag(commit: Bool) {
        guard isPowerDragging else { return }
        cancelPowerRelease()
        guard !isPlaying, !isBreakMode, !isSequenceMode else { return }
        recompute(continuousPreview: usesContinuousTrajectoryPreview)
    }

    // MARK: - Published state

    @Published var cameraMode: AngleTrainingScene.CameraMode = .topDown2DRotated {
        didSet {
            if oldValue != cameraMode {
                if cameraMode != .perspective3D { cancelPendingSelectionCamera() }
                scene.cancelPocketSelectionFeedback()
                if hides3DShotAssists { refreshShotAssistVisibility() }
            }
        }
    }
    /// Opt-in for daily clearance only; 2D always retains its existing guides.
    @Published var hides3DShotAssists = false {
        didSet { if oldValue != hides3DShotAssists { refreshShotAssistVisibility() } }
    }
    var showsShotAssists: Bool { !hides3DShotAssists || cameraMode != .perspective3D }

    private var pendingManualTargetPosition: SCNVector3? {
        guard !automaticRecommendationEnabled, selectionSource != .automatic, !practiceRequiresExplicitAim,
              !isBreakMode, !isFormationEditing, aimMode == .pocket, selectedPocketIndex < 0,
              let key = selectedTargetKey, let target = scene.allBallNodes[key], !target.isHidden else { return nil }
        return target.position
    }

    /// Redraw presentation from the current result without changing or re-solving the shot.
    func refreshShotAssistVisibility() {
        breakRunner?.showsAimAssist = showsShotAssists
        guard !isPlaying else { return }
        if isSequenceMode {
            guard !isSequencePlaying else { return }
            clearTrajectory()
            // Repaint only the frozen step whose opening board is still on screen.
            // A completed shot must never return as a new prediction after a menu change.
            if let solved = solvedShot, matchesCurrentBoard(solved.before) {
                drawTrajectory(solved)
            }
            return
        }
        clearTrajectory()
        guard !isBreakMode else { return }
        freeAimGeometryInput = nil
        if showsShotAssists || scene.tablePreferences?.ghostBallStyle != nil {
            let solved = displayedPreviewShot
            if let solved { drawTrajectory(solved) }
            if aimMode == .free {
                refreshFreeAimOverlay(showsIdealDirection: solved == nil)
                if solved == nil { drawFreeAimPreviewLine() }
            } else if let point = pendingManualTargetPosition {
                scene.setSelectionAimLine(toward: point)
            }
        } else {
            closeupSnapshot = nil
        }
        updatePreviewOpacity()
    }

    private var currentSolvedShotForDisplay: SolvedShot? {
        guard let solved = solvedShot, let intent = currentShotIntent(),
              solved.shot.targetKey == intent.targetKey, solved.shot.pocket == intent.pocket,
              solved.shot.velocity == intent.velocity,
              solved.shot.spinX == intent.spinX, solved.shot.spinY == intent.spinY,
              solved.shot.freeAim?.x == intent.freeAim?.x,
              solved.shot.freeAim?.y == intent.freeAim?.y,
              matchesCurrentBoard(solved.before) else { return nil }
        return solved
    }

    /// Parameter edits may display the last completed physics result from this board.
    /// Selection changes and lifecycle transitions still invalidate that reference.
    private func matchesPreviewContext(_ solved: SolvedShot) -> Bool {
        matchesPreviewSelection(solved.shot) && matchesCurrentBoard(solved.before)
    }

    private func matchesPreviewSelection(_ shot: PlannedShot) -> Bool {
        guard let intent = currentShotIntent() else { return false }
        return shot.isFree == intent.isFree
            && shot.targetKey == intent.targetKey && shot.pocket == intent.pocket
            && shot.selectionContext?.requestedTargetKey == intent.selectionContext?.requestedTargetKey
            && shot.selectionContext?.requestedPocketIndex == intent.selectionContext?.requestedPocketIndex
            && shot.selectionContext?.prefersPocketAssist == intent.selectionContext?.prefersPocketAssist
            && shot.selectionContext?.isManual == intent.selectionContext?.isManual
            && shot.selectionContext?.temporaryFreeReason == intent.selectionContext?.temporaryFreeReason
            && shot.selectionContext?.selectionSource == intent.selectionContext?.selectionSource
            && shot.pocketAim?.x == intent.pocketAim?.x && shot.pocketAim?.y == intent.pocketAim?.y
    }

    private var displayedPreviewShot: SolvedShot? {
        if let current = currentSolvedShotForDisplay,
           current.prediction.feasible, current.prediction.hasFinalTableState { return current }
        guard livePreviewActive, let preview = livePreviewShot, matchesPreviewContext(preview) else { return nil }
        return preview
    }

    private func updatePreviewOpacity() {
        // Keep the completed physical reference at its normal brightness while
        // input and solves interleave. Computation state gates actions, not visibility.
        let opacity: CGFloat = 1
        for node in trajectoryNodes { node.opacity = opacity }
        scene.ghostBallNode?.opacity = opacity
        scene.contactDotNode?.opacity = opacity
    }

    private var usesCurrentFreeAimLine: Bool {
        usesContinuousTrajectoryPreview && aimMode == .free && !isPlaying && !isSequenceMode
            && scene.effectiveTrajectoryDetail == .minimal
    }

    private func displayedDirection(for prediction: ShotPrediction) -> SCNVector3 {
        if usesCurrentFreeAimLine, let direction = freeAimDir { return direction }
        return prediction.cueStrikeDirection
    }
    @Published private(set) var isPlaying = false {
        didSet {
            guard let rig = scene.cameraRig, rig.usesP01Camera else { return }
            rig.p01ShotFrozen = isPlaying || holdingRollingCamera
            if !isPlaying && !holdingRollingCamera { rig.endP01RollingShot() }
        }
    }
    /// Solver work can finish between gesture samples. Action controls stay busy
    /// for the whole adjustment, while the rulers and live previews remain active.
    @Published private(set) var isAimTableDragging = false
    var isAdjustingShot: Bool { isPowerDragging || isAimWheelDragging || isAimTableDragging }
    var shotControlsBusy: Bool { isAdjustingShot || isComputing }
    var showsShotComputationStatus: Bool { isComputing && !isAdjustingShot }

    @Published private(set) var isComputing = false {
        willSet { dailyAimUpdatePending = isComputing == newValue }
        didSet { dailyAimUpdatePending = false }
    }
    @Published private(set) var isFeasible = false {
        willSet { dailyAimUpdatePending = isFeasible == newValue }
        didSet { dailyAimUpdatePending = false }
    }
    @Published private(set) var objectPocketed = false
    @Published private(set) var cuePocketed = false
    @Published private(set) var cutAngleDeg: Double?
    @Published private(set) var statusText: String = "从下方球库摆球，点选目标球与袋口"
    /// 录制开关（#11）：开启后每次击球自动记为序列一杆。
    @Published private(set) var isRecording = false
    /// 是否存在可「重打」回退的上一杆。
    @Published private(set) var canReplay = false
    /// 直击几何失败后的翻袋备选目录（复用 `BankKickSolvePipeline.solveBank`）。
    @Published private(set) var bankAlternatives: [BankEngineSolution] = []
    @Published private(set) var bankAlternativeIndex: Int = 0
    /// 翻袋备选 ≥2 时可「下一解」循环。
    var canCycleBankAlternatives: Bool {
        !isPlaying && !isComputing && bankAlternatives.count >= 2
    }
    /// 展示翻袋备选时暂禁 `spinX/Y` didSet → recompute，避免冲掉目录。
    private var isPresentingBankAlternative = false

    // MARK: - Sequence (recording)

    @Published private(set) var sequence = PositionPlaySequence(name: "未命名走位")
    /// 已记录的步数（= sequence.steps.count）。
    var stepCount: Int { sequence.steps.count }
    /// Selecting a starting shot is non-destructive until its replacement is recorded successfully.
    @Published private(set) var rerecordingStepIndex: Int?
    // Keep the original inputs separate from the new, progressively recorded sequence.
    // Editing-session reference only: inputs and the old landing marker, never live board positions/results.
    @Published private var followingShotTemplate: PositionPlaySequence?
    @Published private var singleShotLandingReference: (index: Int, step: SequenceStep)?

    /// Original result for the shot being edited, never fed back into the physics or live board.
    var authoringLandingReference: (index: Int, point: CanvasPoint?, cuePocketed: Bool)? {
        guard isRecording, !isPlaying, !isSequencePlaying, !isViewingAuthoringInitial else { return nil }
        let reference: (index: Int, step: SequenceStep)
        if let index = authoringTemplateStepIndex, let template = followingShotTemplate {
            reference = (index, template.steps[index])
        } else if rerecordingScope == .singleStep,
                  let index = rerecordingStepIndex, let single = singleShotLandingReference,
                  single.index == index {
            reference = single
        } else { return nil }
        let pocketed = reference.step.cuePocketed || reference.step.potted.contains(PositionPlayBall.cueKey)
        return (reference.index, pocketed ? nil : reference.step.after.onTable[PositionPlayBall.cueKey], pocketed)
    }

    var authoringLandingHint: String? {
        guard let reference = authoringLandingReference else { return nil }
        if reference.cuePocketed { return "原第 \(reference.index + 1) 杆母球落袋，无台面落点" }
        return reference.point == nil ? "原第 \(reference.index + 1) 杆未记录母球落点" : nil
    }

    var authoringTemplateStepIndex: Int? {
        guard let template = followingShotTemplate else { return nil }
        let index = rerecordingStepIndex ?? sequence.steps.count
        return template.steps.indices.contains(index) ? index : nil
    }
    var authoringTemplateHint: String? {
        guard let index = authoringTemplateStepIndex, let template = followingShotTemplate else { return nil }
        if aimMode == .pocket, selectedTargetKey == nil {
            return "原第 \(index + 1) 杆目标球不在台上，请重新选择目标球"
        }
        return "第 \(index + 1)/\(template.steps.count) 杆 · 已带入原参数，可微调后击球"
    }
    enum RerecordingScope { case singleStep, followingSteps }
    @Published private(set) var rerecordingScope: RerecordingScope = .followingSteps
    @Published private var lastSingleRerecordedStepID: UUID?
    private var lastSingleRerecordedStepIndex: Int? {
        lastSingleRerecordedStepID.flatMap { id in sequence.steps.firstIndex { $0.id == id } }
    }
    var authoringCurrentStepIndex: Int? {
        rerecordingStepIndex ?? lastSingleRerecordedStepIndex ?? sequence.steps.indices.last
    }
    var authoringCurrentRerecordingScope: RerecordingScope {
        rerecordingStepIndex != nil ? rerecordingScope
            : (lastSingleRerecordedStepIndex != nil ? .singleStep : .followingSteps)
    }
    @Published private(set) var isViewingAuthoringInitial = false
    private var authoringInitialReturn: (state: RecordedSequencePreviewRestore, poses: BallPoseSnapshot)?

    /// First executed input is authoritative when the author adjusted the opening layout.
    var authoringInitialBoard: BoardSnapshot { sequence.steps.first?.before ?? sequence.initial }

    func showAuthoringInitialBoard() {
        guard isRecording, !isPlaying, !isSequenceMode, !isViewingAuthoringInitial else { return }
        authoringInitialReturn = (RecordedSequencePreviewRestore(
            selection: selectionSnapshot, rails: scene.railInventory.snapshot(), board: currentSnapshot(),
            aimMode: aimMode, velocity: velocity, spinX: spinX, spinY: spinY,
            selectedTargetKey: selectedTargetKey, selectedPocketIndex: selectedPocketIndex, freeAimDir: freeAimDir),
            scene.captureBallPoses())
        invalidatePendingPredict()
        isViewingAuthoringInitial = true
        if let first = sequence.steps.first { restoreShotParams(first.shot) }
        scene.railInventory.clear()
        applyBoard(authoringInitialBoard, cuePose: .reseat)
    }

    func returnFromAuthoringInitialBoard() {
        guard let saved = authoringInitialReturn else { return }
        invalidatePendingPredict()
        authoringInitialReturn = nil
        isViewingAuthoringInitial = false
        restoreEditingState(saved.state)
        applyBoard(saved.state.board, cuePose: .unchanged)
        // Board restoration may auto-select a target; restore the author's exact selection afterwards.
        restoreSelection(saved.state.selection)
        recompute()
        scene.restoreBallPoses(saved.poses)
        scene.railInventory.restore(saved.state.rails)
        updatePocketHighlights()
    }

    /// Viewing never edits history; explicitly starting again uses the same deferred replacement as selecting a shot.
    func beginAuthoringFromInitial() {
        guard isRecording, !isPlaying, !isSequenceMode else { return }
        if !sequence.steps.isEmpty { _ = beginRerecording(at: 0); return }
        let initial = authoringInitialBoard
        returnFromAuthoringInitialBoard()
        clearAuthoringShotHistory()
        applyBoard(initial, cuePose: .reseat)
    }

    // MARK: - Solved-shot context (ADR-P11-03)

    /// 一次求解的完整上下文：击打前快照 + 作者意图 + 预测。「击球/录制」只消费它。
    struct SolvedShot {
        let before: BoardSnapshot
        let shot: PlannedShot
        let prediction: ShotPrediction
        let presentation: CompletedPredictionPresentation

        @MainActor
        init(before: BoardSnapshot, shot: PlannedShot, prediction: ShotPrediction) {
            self.before = before; self.shot = shot; self.prediction = prediction
            presentation = CompletedPredictionPresentation(prediction: prediction)
        }
    }

    private(set) var solvedShot: SolvedShot?

    /// 每杆停稳后的物理事实回调（条 15.10：自由击球页把它喂给规则引擎裁决）。
    var onShotSettled: ((ShotFacts) -> Void)?
    var onShotWillStart: (() -> Void)?
    /// Optional practice consumer receives only the committed, fully played stroke.
    /// Optional practice-owned planning gate and next-shot intent. Ordinary hosts keep automatic selection.
    var practiceLockedTarget: String?
    var practiceLockedPocket: Int?
    /// A planning host confirms its ball and pocket explicitly, independently of recommendations.
    var practiceRequiresExplicitAim = false
    var practiceUsesPlanningRoles = false
    var practiceCanStartShot: (() -> Bool)?
    var onPracticeReadyForNextShot: (() -> Bool)?
    var continuationPocketIndex: Int? { didSet { updatePocketHighlights(); topDownContentRevision &+= 1 } }
    var onCommittedPracticeShot: ((SolvedShot) -> Void)?
    private var strokeGeneration = UUID() {
        didSet {
            holdingRollingCamera = false
            observedRollingShot = false
            deferredObservationTarget = nil
            scene.cameraRig?.endP01RollingShot()
            if let rig = scene.cameraRig, rig.usesP01Camera { rig.p01ShotFrozen = isPlaying }
            p01TargetCameraSelection = nil
            scene.cameraRig?.setTwoViewViewingContext(strokeGeneration)
        }
    }

    /// 桌面目标球数量上限（条 17.4：分离角与走位强制最多 2 颗，让玩家专注感受
    /// 角度/力度/打点对母球轨迹的影响）。nil = 不限。
    var maxTargetBalls: Int?

    /// 目标球上限校验：超限时提示并拒绝摆球。
    private func withinTargetBallCap(adding key: String) -> Bool {
        guard !PositionPlayBall.isCue(key), let cap = maxTargetBalls else { return true }
        let count = onTableKeys.filter { !PositionPlayBall.isCue($0) }.count
        guard count >= cap, !onTableKeys.contains(key) else { return true }
        statusText = "本页最多摆 \(cap) 颗目标球"
        return false
    }

    // MARK: - Internals

    struct TrainingInput: Codable {
        let preference, mode: String
        let target: String?
        let pocket: Int
        let direction: [Float]?
        let velocity, spinX, spinY: Double
        var selectionSource: AimSelectionSource?
    }
    var trainingInput: TrainingInput {
        .init(preference: preferredAimMode.rawValue, mode: aimMode.rawValue, target: selectedTargetKey,
              pocket: selectedPocketIndex, direction: freeAimDir.map { [$0.x, $0.y, $0.z] },
              velocity: velocity, spinX: spinX, spinY: spinY, selectionSource: selectionSource)
    }
    func restoreTrainingInput(_ value: TrainingInput, manual: Bool? = nil) {
        let direction = value.direction.flatMap { $0.count == 3 ? SCNVector3($0[0], $0[1], $0[2]) : nil }
        restoreSelection(.init(preference: AimMode(rawValue: value.preference) ?? .pocket,
            mode: AimMode(rawValue: value.mode) ?? .pocket, reason: nil, target: value.target,
            pocket: value.pocket, direction: direction, manual: manual ?? value.selectionSource.map { $0 != .automatic } ?? true,
            source: value.selectionSource ?? (manual == false ? .automatic : .manualPair)))
        if !automaticRecommendationEnabled, !practiceRequiresExplicitAim { retainManualAim() }
        velocity = value.velocity; spinX = value.spinX; spinY = value.spinY
        recompute()
    }
    private struct AimSelectionSnapshot {
        let preference: AimMode
        let mode: AimMode
        let reason: String?
        let target: String?
        let pocket: Int
        let direction: SCNVector3?
        let manual: Bool
        let source: AimSelectionSource
    }
    private var lastShotSelection: AimSelectionSnapshot?
    private var selectionSnapshot: AimSelectionSnapshot {
        .init(preference: preferredAimMode, mode: aimMode, reason: temporaryFreeReason,
              target: selectedTargetKey, pocket: selectedPocketIndex, direction: freeAimDir, manual: dailyManualSelection, source: selectionSource)
    }
    private func restoreSelection(_ state: AimSelectionSnapshot) {
        selectionChangeDepth += 1
        defer { selectionChangeDepth -= 1 }
        pendingAutomaticPocketFeedback = false
        scene.cancelPocketSelectionFeedback()
        preferredAimMode = state.preference; temporaryFreeReason = state.reason
        selectionSource = state.source
        freeAimDir = state.direction; selectedTargetKey = state.target
        selectedPocketIndex = state.pocket; dailyManualSelection = state.manual; aimMode = state.mode
    }

    private var lastAimDirection: SCNVector3?

    let boardMemory = BoardMemory(page: "composer")
    private var memoryDragging = false
    struct SavedBoard: Codable {
        let board: BoardSnapshot
        let input: TrainingInput
        let manual: Bool
        let preparedBreak: BreakFlowRunner.SavedInput?
    }
    var savedBoard: SavedBoard? {
        guard !isPlaying, !memoryDragging, !isSequenceMode, !isRecording,
              breakRunner?.isBusy != true, breakRunner?.isMemoryDragging != true else { return nil }
        return .init(board: boardBeforeBreak ?? currentSnapshot(), input: trainingInput, manual: dailyManualSelection,
                     preparedBreak: breakRunner?.savedInput)
    }
    func beginBoardMemory(imported: Bool = false) {
        boardMemory.begin(owner: CurrentOwnerContext.shared.ownerKey, changes: objectWillChange,
            imported: imported, capture: { [weak self] in self?.savedBoard },
            restore: { [weak self] value in try self?.restoreSavedBoard(value) })
    }
    func restoreSavedBoard(_ value: SavedBoard) throws {
        try BoardMemoryValidation.check(value.board)
        guard value.input.velocity.isFinite, value.input.spinX.isFinite, value.input.spinY.isFinite,
              (-1..<6).contains(value.input.pocket),
              value.input.direction.map({ $0.count == 3 && $0.allSatisfy(\.isFinite) }) ?? true else {
            throw CocoaError(.coderReadCorrupt)
        }
        if let input = value.preparedBreak {
            guard ((2...10).contains(input.count) || input.count == 15),
                  input.cue.x.isFinite, input.cue.y.isFinite,
                  (0...1).contains(input.cue.x), (0...0.5).contains(input.cue.y),
                  input.direction.map({ $0.count == 3 && $0.allSatisfy(\.isFinite) }) ?? true,
                  input.velocity.isFinite, input.spinX.isFinite, input.spinY.isFinite else {
                throw CocoaError(.coderReadCorrupt)
            }
        }
        cancelDailyAttempt()
        if value.board.onTable.isEmpty { clearTable() } else { loadBoard(value.board) }
        restoreTrainingInput(value.input, manual: value.manual)
        if let input = value.preparedBreak {
            startBreakFlow(game: BreakFlowRunner.game(forBallCount: input.count), manualDeliver: false, seed: input.seed)
            breakRunner?.restoreInput(input)
        } else if scene.cameraRig?.p01AnchoredTransitions == true, aimMode == .pocket,
                  selectedTargetKey != nil, selectedPocketIndex < 0 {
            requestPlayerView(.thirdPerson, animated: false)
        }
    }
    /// 上一杆完整上下文（「重打」回退用，#1/#7）：击打前桌面快照 + 击打参数
    /// （目标球/袋口/速度/打点/瞄准模式与方向），重打时全部恢复。
    private var lastShot: (before: BoardSnapshot, shot: PlannedShot)?
    /// 上一杆击打前的球体姿态（与 `lastShot.before` 配对）。只有本会话真实击出的那一杆才有；
    /// 从存档重放/回退得到的 `lastShot` 没有姿态可考，退回时保持 `.home`。
    private var lastShotBeforePoses: BallPoseSnapshot?
    /// 上一杆是否被自动录入序列（重打时需一并撤回该步）。
    private var lastShotWasRecorded = false
    private let predictQueue = DispatchQueue(label: "com.qiuji.positionplay-predict", qos: .userInitiated)
    private var predictGeneration = 0
    private var predictCancellation: PredictionCancellation?

    deinit { predictCancellation?.cancel(); livePreviewWork?.cancel() }
    /// 求解触发去抖调度（G14）：交互态（拖瞄准线/拖球/刻度轮）挂起求解、停 0.5s 才触发；
    /// 离散态（点选/参数）按原 ~20ms 快速触发。
    private let solveScheduler = SolveDebounceScheduler()
    /// 单飞标志（P3 在途合并）：true = 后台正有一次求解在跑。主线程读写。
    private var predictInFlight = false
    /// 末班车标记（P3）：在途期间来过新请求 ⇒ 收尾时用最新 UI 状态补跑一次（丢弃中间态）。
    private var predictRerunWanted = false

    private var surfaceY: Float { scene.surfaceY }

    // MARK: - Ball name mapping (board key ↔ predictor name)

    private func boardKey(forPredName name: String, shot: PlannedShot) -> String {
        if name == ShotInput.cueBallName { return PositionPlayBall.cueKey }
        if !shot.isFree, name == ShotInput.targetBallName { return shot.targetKey }
        return name
    }

    // MARK: - Setup

    #if DEBUG
    private(set) var entryTiming: [String: Double] = [:]
    /// Value-only events from the prediction actually selected for sequence playback.
    var sequenceShotEventsObserver: ((UUID, [ShotEvent]) -> Void)?
    #endif

    func setupScene(mobileRendering: Bool = MobileTableRendering.isEnabled,
                    loadsDefaultLayout: Bool = true) {
        let entryStart = CACurrentMediaTime()
        scene.setupScene(mobileRendering: mobileRendering)
        #if DEBUG
        let visualStart = CACurrentMediaTime()
        #endif
        scene.setupVisualizationNodes()
        #if DEBUG
        entryTiming["visualNodesMs"] = (CACurrentMediaTime() - visualStart) * 1000
        let pocketStart = CACurrentMediaTime()
        #endif
        pocketMarkers = scene.addPocketMarkers()
        #if DEBUG
        entryTiming["pocketMarkersMs"] = (CACurrentMediaTime() - pocketStart) * 1000
        #endif
        scene.hideAllBalls()
        scene.hideCueStick()
        // 顶视取景由 AngleSceneView 的 autoFitsRotatedTable 按视口自适应
        //（球桌完整可见 + 双轴居中，ADR-P11-08），此处只复位平移。
        scene.cameraRig?.topDownPanOffset = .zero
        if loadsDefaultLayout { applyDefaultLayout() }
        #if DEBUG
        entryTiming["sceneSetupMs"] = (CACurrentMediaTime() - entryStart) * 1000
        #endif
    }

    /// 开箱默认球形：母球 + 1、2 号，便于立刻上手；用户可自由增删。
    private func applyDefaultLayout() {
        place(key: PositionPlayBall.cueKey, normalized: CanvasPoint(x: 0.30, y: 0.30),
              cuePose: .reseat)
        place(key: "_1", normalized: CanvasPoint(x: 0.62, y: 0.20))
        place(key: "_2", normalized: CanvasPoint(x: 0.78, y: 0.34))
        refreshOnTableKeys()
        selectedTargetKey = automaticRecommendationEnabled ? "_1" : nil
        selectBestPocket()
        pendingAutomaticPocketFeedback = aimMode == .pocket && selectedPocketIndex >= 0
        recompute()
    }

    @discardableResult
    func moveDailyCue(node: SCNNode, world: SCNVector3, placement: DailyCuePlacement) -> Bool {
        guard placement != .none else { return false }
        let r = AngleSceneCalculator.ballRadius
        guard abs(world.x) <= AngleSceneCalculator.innerLength / 2 - r,
              abs(world.z) <= AngleSceneCalculator.innerWidth / 2 - r,
              placement != .behindHeadString || world.x > AngleSceneCalculator.innerLength / 4,
              !overlapsExisting(world, excluding: PositionPlayBall.cueKey) else { return false }
        let safe = AngleSceneCalculator.clampAwayFromPockets(world, surfaceY: surfaceY)
        guard abs(safe.x - world.x) < 0.001, abs(safe.z - world.z) < 0.001 else { return false }
        invalidateTwoViewContextForMovement(from: node.position, to: safe)
        node.position = safe
        recompute(interactive: true)
        return true
    }

    func respotDailyBalls(_ keys: Set<String>) {
        let r = AngleSceneCalculator.ballRadius
        let half = AngleSceneCalculator.innerLength / 2
        for key in keys.sorted() {
            let occupied = scene.allBallNodes.filter { $0.key != key && !$0.value.isHidden }.map { $0.value.position }
            let foot = -half / 2
            if let x = DailyRespotPlacement.closestFreeX(foot: foot, lower: -half + r,
                upper: half - r, radius: r, occupied: occupied) {
                scene.showBall(key: key, scenePosition: SCNVector3(x, surfaceY + r, 0))
            }
        }
        refreshOnTableKeys()
    }

    /// A new daily attempt owns all subsequent callbacks; the cancelled stroke cannot settle it.
    func cancelDailyAttempt() {
        strokeGeneration = UUID()
        if replayReturnContext != nil {
            scene.railInventory.cancelPlayback()
            finishPlayback()
        }
        invalidatePendingPredict()
        if isBreakMode { cancelBreakFlow() }
        scene.allBallNodes.values.forEach { TableBallPulse.restore($0); $0.removeAllActions() }
        scene.cueStick?.rootNode.removeAllActions()
        scene.hideCueStick()
        ShotAudioScheduler.shared.cancel()
        isPlaying = false
        cameraTransitionBusy = false
        canReplay = false
        canPlayback = false
        clearTrajectory()
    }

    /// 以外部球形（如拍照建球形产出的快照）替换当前桌面，并恢复编排求解。
    /// 空快照不改动默认球形（保持开箱可用）。
    func loadBoard(_ snapshot: BoardSnapshot) {
        loadBoard(snapshot, alreadyOnTable: false)
    }

    private func loadBoard(_ snapshot: BoardSnapshot, alreadyOnTable: Bool) {
        lastCameraDecisionInput = nil
        guard !isPlaying, !snapshot.onTable.isEmpty else { return }
        if !alreadyOnTable { scene.cameraRig?.resetClothForNewBoard() }
        authoringInitialReturn = nil
        isViewingAuthoringInitial = false
        selectionChangeDepth += 1
        defer { selectionChangeDepth -= 1; recompute() }
        invalidatePendingPredict()
        dailyManualSelection = false
        selectionSource = .automatic
        selectedTargetKey = nil
        selectedPocketIndex = -1
        if !alreadyOnTable { scene.railInventory.clear() }
        recordedRailsBefore.removeAll()
        lastShotBeforeRails = PocketRailSnapshot()
        rerecordingStepIndex = nil
        followingShotTemplate = nil
        singleShotLandingReference = nil
        sequence = PositionPlaySequence(name: sequence.name)
        lastShot = nil
        lastShotSelection = nil
        lastShotBeforePoses = nil
        lastShotWasRecorded = false
        canReplay = false
        canPlayback = false
        lastPlaybackContext = nil
        if alreadyOnTable {
            scene.invalidatePerspectiveView()
            if scene.cameraRig?.p01AnchoredTransitions != true { scene.cameraRig?.setTwoViewViewingContext(UUID()) }
            settleP01CameraOnCurrentCue()
            refreshBoardSelection(snapshot, settlingBreak: true)
        } else {
            applyBoard(snapshot, cuePose: .reseat)
        }
    }

    /// 载入一条已存序列并进入「续接编辑」态（存档 + 在原有基础上修改）。
    ///
    /// 按每杆保存的方向与当前引擎重建结果。旧草稿缺方向时仅在编辑器求瞄。
    /// 一旦某杆不可行
    /// 即停在该杆之前，把桌面留给作者从这里修。重放完开启录制续接，末杆可「重打」删除重编。
    /// - Returns: (成功重放杆数, 存档总杆数)；`replayed < total` 表示第 `replayed+1` 杆已崩、需人工修。
    @discardableResult
    func loadSequenceForEditing(_ archived: PositionPlaySequence) -> (replayed: Int, total: Int) {
        guard !isPlaying else { return (0, archived.steps.count) }
        invalidatePendingPredict()
        isRecording = false
        lastShot = nil
        lastShotSelection = nil
        lastShotBeforePoses = nil
        lastShotWasRecorded = false
        canReplay = false
        canPlayback = false
        lastPlaybackContext = nil

        scene.railInventory.clear()
        recordedRailsBefore.removeAll()
        var rebuilt = PositionPlaySequence(
            id: archived.id, name: archived.name,
            initial: archived.initial, steps: [],
            createdAt: archived.createdAt, updatedAt: Date()
        )
        // 每杆以**存档里该杆自己的 `before`** 为输入（作者确认过的局面，含击打间的手动摆球
        // 调整），按保存方向重新模拟。不能从 initial 链式推进：那会把作者在
        // 杆与杆之间挪过球的修正全部丢掉（重放结果 ≠ 存档，保存后再进看似「没更新」）。
        var landing = archived.initial          // 重放结束后呈现给作者的桌面
        var brokenShot: PlannedShot?            // 新物理下不可行的那杆（停在其击打前）
        for step in archived.steps {
            let before = step.before
            let resolved = step.recordedDirection == nil
                ? PositionPlayShotSolver.solve(before: before, shot: step.shot, surfaceY: surfaceY)
                : SequenceReplayResolver.solve(step: step, surfaceY: surfaceY)
            guard let pred = resolved, pred.feasible, pred.hasFinalTableState else {
                landing = before
                brokenShot = step.shot
                break
            }
            placeSequenceBoard(before)
            let beforeRails = scene.railInventory.snapshot()
            if let recorder = pred.recorder, let railShot = scene.railInventory.beginShot(recorder: recorder) {
                for key in before.onTable.keys {
                    let alias = PositionPlayShotSolver.predName(boardKey: key, shot: step.shot)
                    guard railShot.timeline.incoming[alias] != nil, let node = scene.allBallNodes[key] else { continue }
                    scene.railInventory.bind(node, alias: alias, to: railShot)
                    scene.railInventory.beginTail(alias: alias, source: node, shot: railShot)
                    node.isHidden = true
                }
                scene.railInventory.render(railShot, at: railShot.timeline.duration, complete: true)
            }
            let potted = Set(pred.pocketedBalls.map { boardKey(forPredName: $0, shot: step.shot) })
            var afterDict: [String: CanvasPoint] = [:]
            for key in before.onTable.keys where !potted.contains(key) {
                let predN = PositionPlayShotSolver.predName(boardKey: key, shot: step.shot)
                if let p = pred.finalPositions[predN] {
                    let n = AngleSceneCalculator.sceneToNormalized(position: p)
                    afterDict[key] = CanvasPoint(x: Double(n.x), y: Double(n.y))
                } else {
                    afterDict[key] = before.onTable[key]
                }
            }
            let after = BoardSnapshot(onTable: afterDict)
            rebuilt.steps.append(SequenceStep(
                before: before, shot: step.shot, after: after,
                potted: Array(potted),
                cuePocketed: pred.cuePocketed, objectPocketed: pred.objectPocketed,
                note: step.note, recordedDirection: pred.recordedDirection,
                analysis: ShotAnalysis.make(prediction: pred, shot: step.shot, before: before, surfaceY: scene.surfaceY)
            ))
            if let rebuiltStep = rebuilt.steps.last { recordedRailsBefore[rebuiltStep.id] = beforeRails }
            landing = after
        }

        rerecordingStepIndex = nil
        followingShotTemplate = nil
        singleShotLandingReference = nil
        sequence = rebuilt
        isRecording = true
        // 末杆可「重打」：删掉重放出的最后一杆并退回其击打前，供作者重编（与真实击球后一致）。
        if let last = rebuilt.steps.last {
            lastShot = (last.before, last.shot)
            lastShotBeforeRails = recordedRailsBefore[last.id] ?? PocketRailSnapshot()
            lastShotBeforePoses = nil   // 存档重放，无实拍姿态可考
            lastShotWasRecorded = true
            canReplay = true
        }
        // 停在崩掉那杆的击打前时，恢复该杆原击打参数，作者以原意图为起点修。
        if let shot = brokenShot { restoreShotParams(shot) }
        applyBoard(landing, cuePose: .reseat)
        return (rebuilt.steps.count, archived.steps.count)
    }

    /// Batch authoring loads archives verbatim: opening an old sequence must not re-solve or truncate it.
    func loadSequenceForSelectiveRerecording(_ archived: PositionPlaySequence) {
        guard !isPlaying, !isSequencePlaying else { return }
        authoringInitialReturn = nil
        isViewingAuthoringInitial = false
        invalidatePendingPredict()
        followingShotTemplate = nil
        singleShotLandingReference = nil
        sequence = archived
        recordedRailsBefore.removeAll()
        isRecording = true
        resumeSequenceAppending()
    }

    @discardableResult
    func beginRerecording(at index: Int, scope: RerecordingScope = .followingSteps) -> Bool {
        guard isRecording, !isPlaying, !isSequencePlaying,
              sequence.steps.indices.contains(index) else { return false }
        returnFromAuthoringInitialBoard()
        invalidatePendingPredict()
        if scope == .followingSteps {
            singleShotLandingReference = nil
            if followingShotTemplate == nil { followingShotTemplate = sequence }
        } else {
            followingShotTemplate = nil
            // Retrying a replacement keeps its original goal, rather than the newly computed after.
            if singleShotLandingReference?.index != index {
                singleShotLandingReference = (index, sequence.steps[index])
            }
        }
        rerecordingStepIndex = index
        rerecordingScope = scope
        let step = sequence.steps[index]
        clearAuthoringShotHistory()
        restoreShotParams(step.shot)
        applyBoard(step.before, cuePose: .reseat)
        canReplay = true
        return true
    }

    /// Cancels a pending selection or returns to the last recorded stop for appending.
    func resumeSequenceAppending() {
        guard !isPlaying, !isSequencePlaying else { return }
        followingShotTemplate = nil
        singleShotLandingReference = nil
        returnFromAuthoringInitialBoard()
        invalidatePendingPredict()
        rerecordingStepIndex = nil
        clearAuthoringShotHistory()
        if let last = sequence.steps.last {
            lastShot = (last.before, last.shot)
            lastShotWasRecorded = true
            canReplay = true
            restoreShotParams(last.shot)
        }
        applyBoard(sequence.currentBoard, cuePose: .reseat)
    }

    private func clearAuthoringShotHistory() {
        lastSingleRerecordedStepID = nil
        lastShot = nil
        lastShotSelection = nil
        lastShotBeforePoses = nil
        lastShotWasRecorded = false
        lastPlaybackContext = nil
        lastShotBeforeRails = PocketRailSnapshot()
        scene.railInventory.clear()
        canReplay = false
        canPlayback = false
    }

    // MARK: - Board queries

    private func visibleBoardPoint(for key: String) -> CanvasPoint? {
        guard let node = scene.allBallNodes[key], !node.isHidden else { return nil }
        let n = AngleSceneCalculator.sceneToNormalized(position: node.position)
        return CanvasPoint(x: Double(n.x), y: Double(n.y))
    }

    /// 当前桌面快照（从场景节点读取，单一真相）。
    func currentSnapshot() -> BoardSnapshot {
        var dict: [String: CanvasPoint] = [:]
        for key in onTableKeys {
            if let point = visibleBoardPoint(for: key) { dict[key] = point }
        }
        return BoardSnapshot(onTable: dict)
    }

    /// 可拖动的球节点（在桌全部）。
    var draggableBalls: [SCNNode] {
        onTableKeys.compactMap { scene.allBallNodes[$0] }
    }

    /// 可点选的球节点（在桌、非母球）。
    var selectableBalls: [SCNNode] {
        onTableKeys
            .filter { !PositionPlayBall.isCue($0) }
            .compactMap { scene.allBallNodes[$0] }
    }

    /// 仅母球可拖（自由击球页 P10.1：禁止摆球，母球仍可拖用于自由球/走位微调）。
    var draggableCueOnly: [SCNNode] {
        guard let cue = scene.allBallNodes[PositionPlayBall.cueKey], !cue.isHidden else { return [] }
        return [cue]
    }

    /// 球桌外框实测半尺寸（世界 X/Z）；供屏幕布局对齐球桌矩形（ShotStageProxy）。
    /// 装桌前 cameraRig 尚未回填时用 USDZ 兜底常量。
    var tableOuterHalfExtents: (length: Double, width: Double) {
        if let rig = scene.cameraRig {
            return (rig.tableOuterHalfLength, rig.tableOuterHalfWidth)
        }
        return (ShotTableLayout.defaultHalfLength, ShotTableLayout.defaultHalfWidth)
    }

    // MARK: - Palette (place / remove)

    private func refreshOnTableKeys() {
        onTableKeys = availableBallKeys.filter { !(scene.allBallNodes[$0]?.isHidden ?? true) }
    }

    /// 从球库把一颗球放上桌（自动找一个空位）。
    func placeFromPalette(_ key: String, submitsCameraDecision: Bool = true) {
        let before = cameraDecisionInput
        defer { if submitsCameraDecision { commitCameraDecision(from: before) } }
        guard !isPlaying, !isSequenceMode, withinTargetBallCap(adding: key) else { return }
        let pos = freeNormalizedSlot()
        place(key: key, normalized: pos, cuePose: .reseat)
        finishPalettePlacement(key)
    }

    /// 从球库把一颗球放到指定世界坐标（拖拽落点）。落点会被钳制在台面且不与其它球重叠。
    func placeFromPalette(_ key: String, atWorld world: SCNVector3) {
        let before = cameraDecisionInput
        defer { commitCameraDecision(from: before) }
        guard !isPlaying, !isSequenceMode, withinTargetBallCap(adding: key) else { return }
        guard let node = scene.allBallNodes[key] else { return }
        let clamped = clampMultiBall(world, movingNode: node)
        let n = AngleSceneCalculator.sceneToNormalized(position: clamped)
        place(key: key, normalized: CanvasPoint(x: Double(n.x), y: Double(n.y)),
              cuePose: .reseat)
        finishPalettePlacement(key)
    }

    private func finishPalettePlacement(_ key: String) {
        refreshOnTableKeys()
        if shouldRecommendAfterBoardEdit {
            autoSelectTarget()
        } else if automaticRecommendationEnabled, !practiceRequiresExplicitAim, !PositionPlayBall.isCue(key), selectedTargetKey == nil {
            selectedTargetKey = key
            selectBestPocket()
        }
        recompute()
    }

    /// 把一颗在桌球撤下回库。
    func removeFromTable(_ key: String) {
        let before = cameraDecisionInput
        defer { commitCameraDecision(from: before) }
        guard !isPlaying else { return }
        scene.hideBall(key: key)
        if selectedTargetKey == key { selectedTargetKey = nil }
        refreshOnTableKeys()
        if shouldRecommendAfterBoardEdit || selectedTargetKey == nil { autoSelectTarget() }
        recompute()
    }

    private var shouldRecommendAfterBoardEdit: Bool {
        automaticRecommendationEnabled && usesAttackRecommendations && !practiceRequiresExplicitAim && preferredAimMode == .pocket
            && (!dailyManualSelection || selectedTargetKey == nil)
    }

    private func place(key: String, normalized: CanvasPoint,
                       cuePose: CueBallPosePolicy = .home) {
        let scenePos = AngleSceneCalculator.normalizedToScene(
            point: CGPoint(x: normalized.x, y: normalized.y), surfaceY: surfaceY
        )
        scene.showBall(key: key, scenePosition: scenePos, cuePose: cuePose)
        if key == PositionPlayBall.cueKey, !isPlaying {
            scene.cameraRig?.setTwoViewViewingContext(UUID())
        }
    }

    /// 在台面网格上找一个不与现有球重叠的归一化空位。
    private func freeNormalizedSlot() -> CanvasPoint {
        let candidates: [CanvasPoint] = stride(from: 0.15, through: 0.85, by: 0.1).flatMap { x in
            stride(from: 0.12, through: 0.40, by: 0.08).map { y in CanvasPoint(x: x, y: y) }
        }
        for c in candidates {
            let scenePos = AngleSceneCalculator.normalizedToScene(
                point: CGPoint(x: c.x, y: c.y), surfaceY: surfaceY
            )
            if !overlapsExisting(scenePos, excluding: nil) { return c }
        }
        return CanvasPoint(x: 0.5, y: 0.25)
    }

    private func overlapsExisting(_ pos: SCNVector3, excluding key: String?) -> Bool {
        for k in onTableKeys where k != key {
            guard let node = scene.allBallNodes[k], !node.isHidden else { continue }
            if AngleSceneCalculator.horizontalDistance(pos, node.position) < 2.2 * AngleSceneCalculator.ballRadius {
                return true
            }
        }
        return false
    }

    /// A real board edit invalidates FP shot memory without moving the table-relative TP eye.
    /// TP profile and memory are independent of the ball layout; the core retains them.
    private func invalidateTwoViewContextForMovement(from old: SCNVector3, to new: SCNVector3) {
        if scene.cameraRig?.usesP01Camera == true {
            if (old-new).length() > 0.00001 { strokeGeneration = UUID() }
            return
        }
        guard old.x != new.x || old.y != new.y || old.z != new.z,
              scene.cameraRig?.usesTwoViewCameraControls == true,
              let snapshot = scene.cameraRig?.twoViewSnapshot,
              snapshot.entryContext == snapshot.context else { return }
        strokeGeneration = UUID()
    }

    /// Selection changes invalidate a shot-specific FP memory, while retaining the table rail.
    private func invalidateTwoViewContextForSelection(from old: AimSelectionSnapshot) {
        if scene.cameraRig?.usesP01Camera == true, old.target == selectedTargetKey, old.pocket == selectedPocketIndex { return }
        let directionChanged = old.direction?.x != freeAimDir?.x || old.direction?.z != freeAimDir?.z
        guard !isPlaying, scene.cameraRig?.usesTwoViewCameraControls == true,
              old.target != selectedTargetKey || old.pocket != selectedPocketIndex
                || old.mode != aimMode || directionChanged else { return }
        strokeGeneration = UUID()
    }

    // MARK: - Drag

    func dragBegan(node: SCNNode) {
        scene.cancelPocketSelectionFeedback()
        guard !isPlaying, !isSequenceMode else { return }
        boardMemory.save()
        dragDecisionInput = cameraDecisionInput
        memoryDragging = true
        if cameraMode == .perspective3D, !temporaryTopDownActive, !isBreakMode,
           node === scene.cueBallNode, let rig = scene.cameraRig, rig.p01AnchoredTransitions {
            cancelPendingSelectionCamera()
            p01TargetCameraSelection = nil
            rig.beginP01CueDrag(at: node.simdPosition)
        }
        TableBallPulse.beginDrag(node)
    }

    func dragMoved(node: SCNNode, worldPosition: SCNVector3) {
        guard !isPlaying, !isSequenceMode else { return }
        let clamped = clampMultiBall(worldPosition, movingNode: node)
        invalidateTwoViewContextForMovement(from: node.position, to: clamped)
        node.position = clamped
        refreshSelectionRing()   // 即时跟随（选中环无防抖，避免滞后）
        recompute(interactive: true)   // G14：拖球期间不求解，仅几何预览
    }

    func dragEnded(node: SCNNode) {
        defer { boardMemory.save() }
        guard !isPlaying, !isSequenceMode else { return }
        memoryDragging = false
        TableBallPulse.endDrag(node)
        if shouldRecommendAfterBoardEdit {
            autoSelectTarget()
        } else if usesAutomaticPocketFallback, preferredAimMode == .pocket, aimMode == .pocket,
           (0..<6).contains(selectedPocketIndex), directPocketAssessment(selectedPocketIndex) == .unavailable {
            selectionChangeDepth += 1
            enterTemporaryFree("当前线路无法直进，已切到自由模式", preservesSolvedDirection: true)
            selectionChangeDepth -= 1
        }
        let rig = scene.cameraRig
        let heldCue = node === scene.cueBallNode && rig?.isHoldingP01CueDrag == true
        if heldCue { cancelPendingSelectionCamera() }
        recompute(interactive: true)   // G14：拖球结束后按 idle 0.5s（无新输入）触发求解
        if heldCue { rig?.endP01CueDrag(at: node.simdPosition, animated: !UIAccessibility.isReduceMotionEnabled) }
        if let before = dragDecisionInput { dragDecisionInput = nil; commitCameraDecision(from: before) }
    }

    /// 摆球精调：按屏幕方向移动一颗在桌球一步（默认 0.5mm），经 `clampMultiBall` 钳制。
    /// 返回是否真的发生了位移（撞库/叠球撞墙时为 false，供长按连发停住）。
    @discardableResult
    func nudgeBall(key: String,
                   direction: BallNudgeDirection,
                   stepMeters: Float = BallNudgeMath.fineStepMeters) -> Bool {
        guard !isPlaying, !isSequenceMode, onTableKeys.contains(key),
              let node = scene.allBallNodes[key], !node.isHidden else { return false }
        let d = BallNudgeMath.delta(for: direction, stepMeters: stepMeters)
        let target = SCNVector3(node.position.x + d.dx, node.position.y, node.position.z + d.dz)
        let clamped = clampMultiBall(target, movingNode: node)
        let moved = abs(clamped.x - node.position.x) > 1e-7
            || abs(clamped.z - node.position.z) > 1e-7
        guard moved else { return false }
        invalidateTwoViewContextForMovement(from: node.position, to: clamped)
        node.position = clamped
        refreshSelectionRing()
        recompute(interactive: true)
        return true
    }

    /// 多球摆位钳制：库内 + 远离袋口 + 不与任意其他在桌球重叠。
    /// Pure preview: same constraints as the committed palette placement.
    func palettePlacement(_ key: String, atWorld world: SCNVector3) -> SCNVector3? {
        guard let node = scene.allBallNodes[key] else { return nil }
        return clampMultiBall(world, movingNode: node)
    }

    private func clampMultiBall(_ pos: SCNVector3, movingNode: SCNNode) -> SCNVector3 {
        var p = AngleSceneCalculator.clampAwayFromPockets(pos, surfaceY: surfaceY)
        let halfL = AngleSceneCalculator.innerLength / 2
        let halfW = AngleSceneCalculator.innerWidth / 2
        let r = AngleSceneCalculator.ballRadius
        let minDist: Float = 2 * r + 0.001
        // 迭代推开（最多几次），处理多球拥挤。
        for _ in 0..<6 {
            var moved = false
            for k in onTableKeys {
                guard let other = scene.allBallNodes[k], other !== movingNode, !other.isHidden else { continue }
                let dx = p.x - other.position.x
                let dz = p.z - other.position.z
                let dist = sqrtf(dx * dx + dz * dz)
                if dist < minDist {
                    if dist > 0.0001 {
                        p.x = other.position.x + (dx / dist) * minDist
                        p.z = other.position.z + (dz / dist) * minDist
                    } else {
                        p.x += minDist
                    }
                    moved = true
                }
            }
            p.x = max(-halfL + r, min(halfL - r, p.x))
            p.z = max(-halfW + r, min(halfW - r, p.z))
            if !moved { break }
        }
        return SCNVector3(p.x, surfaceY + r, p.z)
    }

    // MARK: - Selection / aiming

    func selectTarget(node: SCNNode) {
        guard let key = scene.ballKey(for: node) else { return }
        selectTarget(key: key)
    }

    @discardableResult
    func selectTarget(key: String) -> Bool {
        guard practiceLockedTarget == nil || practiceLockedTarget == key else { return false }
        defer { if temporaryTopDownActive { topDownContentRevision &+= 1 } }
        guard !isPlaying, !PositionPlayBall.isCue(key), onTableKeys.contains(key),
              !(usesAutomaticPocketFallback && (isBreakMode || isSequenceMode)) else { return false }
        let candidates = Set(onTableKeys.filter { !PositionPlayBall.isCue($0) })
        if let legalAimTargets, !legalAimTargets(candidates).contains(key) { return false }
        let decisionBefore = cameraDecisionInput
        let aimBefore = freeAimDir.map { SIMD3<Float>($0) }
        cameraDecisionActionDepth += 1
        defer {
            cameraDecisionActionDepth -= 1
            commitCameraDecision(from: decisionBefore,
                force: aimMode == .free && aimBefore != freeAimDir.map { SIMD3<Float>($0) })
        }
        let previousSelection = selectionSnapshot
        if let rig = p01SelectionCamera, aimMode == .free,
           let target = scene.allBallNodes[key], !target.isHidden {
            dailyManualSelection = true
            selectionSource = .manualTarget
            selectedTargetKey = key
            selectedPocketIndex = -1
            scene.cancelPocketSelectionFeedback()
            alignFreeSelection(toward: target.position, rig: rig)
            scene.confirmBallSelection(key: key)
            return true
        }
        if previousSelection.target != key || selectionSource != .manualPair {
            selectionSource = .manualTarget
        }
        if !automaticRecommendationEnabled, !practiceRequiresExplicitAim, previousSelection.target != key {
            selectedPocketIndex = -1
            temporaryFreeReason = nil
            aimMode = preferredAimMode
        }
        let rig = scene.cameraRig
        if rig?.usesP01Camera == true, previousSelection.target == key {
            dailyManualSelection = true
            scene.cancelPocketSelectionFeedback()
            scene.confirmBallSelection(key: key)
            if aimMode == .pocket { scene.confirmPocketSelection(at: selectedPocketIndex, emitsHaptic: false) }
            if !automaticRecommendationEnabled, aimMode == .pocket, selectedPocketIndex < 0 {
                recompute()
            }
            return true
        }
        let camera = p01SelectionCamera
        if scene.cameraRig?.usesRailCameraControls == true, cameraMode == .perspective3D,
           scene.cameraRig?.usesTwoViewCameraControls != true {
            pendingCameraTarget = key
        }
        dailyManualSelection = true
        scene.cancelPocketSelectionFeedback()
        selectionChangeDepth += 1
        defer {
            selectionChangeDepth -= 1
            recompute()
            if aimMode == .pocket { scene.confirmPocketSelection(at: selectedPocketIndex, emitsHaptic: false) }
            if camera == nil {
                invalidateTwoViewContextForSelection(from: previousSelection)
                queueSelectionCamera()
            }
        }
        if practiceRequiresExplicitAim {
            if selectedTargetKey != key { selectedPocketIndex = -1 }
            selectedTargetKey = key
        } else if usesAutomaticPocketFallback {
            selectedTargetKey = key
            if preferredAimMode == .pocket { selectBestPocket() }
            else if let node = scene.allBallNodes[key] { setFreeAim(toward: node.position) }
        } else if aimMode == .free {
            if let node = scene.allBallNodes[key], !node.isHidden { setFreeAim(toward: node.position) }
        } else {
            selectedTargetKey = key
            selectBestPocket()
        }
        recompute()
        scene.confirmBallSelection(key: key)
        return true
    }

    func selectPocket(at index: Int) {
        guard practiceLockedPocket == nil || practiceLockedPocket == index else { return }
        defer { if temporaryTopDownActive { topDownContentRevision &+= 1 } }
        guard !isPlaying, !isBreakMode, !isSequenceMode, (0..<6).contains(index),
              let cue = scene.cueBallNode, !cue.isHidden else { return }
        let decisionBefore = cameraDecisionInput
        cameraDecisionActionDepth += 1
        defer { cameraDecisionActionDepth -= 1; commitCameraDecision(from: decisionBefore) }
        if let rig = p01SelectionCamera, aimMode == .free, selectionSource != .automatic,
           let key = selectedTargetKey, let target = scene.allBallNodes[key], !target.isHidden {
            selectedPocketIndex = index
            let pocket = dailyCandidates(keys: [key]).first { $0.pocketIndex == index }?.aim
                ?? AngleSceneCalculator.pocketPositions(surfaceY: surfaceY)[index]
            let ghost = AngleSceneCalculator.ghostBallPosition(targetBall: target.position, pocket: pocket,
                                                               ballRadius: AngleSceneCalculator.ballRadius)
            selectionSource = .manualPair
            selectionChangeDepth += 1
            if preferredAimMode == .pocket, directPocketAssessment(index) != .unavailable {
                temporaryFreeReason = nil
                aimMode = .pocket
                onAimModeNotice?("进袋模式")
            }
            selectionChangeDepth -= 1
            scene.cancelPocketSelectionFeedback()
            alignFreeSelection(toward: ghost, rig: rig)
            confirmPocketClick(at: index)
            return
        }
        let previousSelection = selectionSnapshot
        scene.cancelPocketSelectionFeedback()
        if preferredAimMode == .free || (!usesAutomaticPocketFallback && aimMode == .free) {
            // Explicit free preference keeps its existing cue-to-pocket meaning.
            p01TargetCameraSelection = nil
            selectionSource = .manualPair
            selectedPocketIndex = index
            setFreeAim(toward: AngleSceneCalculator.pocketPositions(surfaceY: surfaceY)[index])
            invalidateTwoViewContextForSelection(from: previousSelection)
            confirmPocketClick(at: index)
            return
        }
        guard let key = selectedTargetKey, let target = scene.allBallNodes[key], !target.isHidden else {
            onAimSelectionNotice?("请先选择目标球")
            return
        }
        selectionSource = .manualPair
        let assessment = directPocketAssessment(index)
        let available = assessment != .unavailable
        if selectedPocketIndex == index, dailyManualSelection,
           (available && aimMode == .pocket || !available && temporaryFreeReason != nil) {
            confirmPocketClick(at: index)
            return
        }
        p01TargetCameraSelection = nil
        selectionChangeDepth += 1
        defer {
            selectionChangeDepth -= 1
            let camera = p01SelectionCamera
            recompute()
            confirmPocketClick(at: index)
            if camera == nil {
                invalidateTwoViewContextForSelection(from: previousSelection)
                if scene.cameraRig?.usesP01Camera == true { queueSelectionCamera() }
            }
        }
        dailyManualSelection = true
        selectedPocketIndex = index
        if available || !usesAutomaticPocketFallback {
            let restoring = aimMode == .free
            temporaryFreeReason = nil
            aimMode = .pocket
            if restoring { onAimModeNotice?("进袋模式") }
        } else {
            enterTemporaryFree("该袋口无法直进，已切到自由模式", preservesSolvedDirection: true)
        }
    }

    private var p01SelectionCamera: CameraRig? {
        guard cameraMode == .perspective3D, !temporaryTopDownActive,
              !isBreakMode, !isSequenceMode, !isFormationEditing,
              let rig = scene.cameraRig, rig.p01AnchoredTransitions else { return nil }
        return rig
    }

    private func alignFreeSelection(toward point: SCNVector3, rig: CameraRig) {
        if let cue = scene.cueBallNode, let aim = p01Bearing(from: cue.position, toward: point) { freeAimDir = aim }
        closeupGate.noteAimChanged()
        recompute()
    }

    private func p01Bearing(from cue: SCNVector3, toward point: SCNVector3) -> SCNVector3? {
        let delta = SCNVector3(point.x - cue.x, 0, point.z - cue.z)
        return delta.length() > 0.00001 ? delta.normalized() : nil
    }

    private func confirmPocketClick(at index: Int) {
        scene.confirmPocketSelection(at: index, source: .manual)
    }

    /// 自由模式：点击桌面任意点设定瞄准方向（母球 → 点击点）。袋口模式忽略。
    func handleTableTap(world: SCNVector3) {
        guard !isFormationEditing, aimMode == .free, !isPlaying else { return }
        p01TargetCameraSelection = nil
        let previousSelection = selectionSnapshot
        defer { invalidateTwoViewContextForSelection(from: previousSelection) }
        setFreeAim(toward: world)
    }

    private func setFreeAim(toward world: SCNVector3) {
        guard let cue = scene.allBallNodes[PositionPlayBall.cueKey], !cue.isHidden else { return }
        let dx = world.x - cue.position.x
        let dz = world.z - cue.position.z
        let len = sqrtf(dx * dx + dz * dz)
        guard len > 0.02 else { return }
        freeAimDir = SCNVector3(dx / len, 0, dz / len)
        closeupGate.noteAimChanged()
        recompute()
    }

    private func defaultFreeAim() -> SCNVector3? {
        if let aim = lastAimDirection { return aim }
        guard let cue = scene.allBallNodes[PositionPlayBall.cueKey], !cue.isHidden else { return nil }
        if let t = selectedTargetKey, let tn = scene.allBallNodes[t], !tn.isHidden {
            let dx = tn.position.x - cue.position.x
            let dz = tn.position.z - cue.position.z
            let len = sqrtf(dx * dx + dz * dz)
            if len > 0.02 { return SCNVector3(dx / len, 0, dz / len) }
        }
        return SCNVector3(1, 0, 0)
    }

    /// 自由瞄准方向的屏幕罗盘角（坐标契约见 `AngleSceneCalculator.bearingDeg`）。
    /// nil = 非自由模式 / 方向未定。
    var freeAimBearingDeg: Float? {
        guard aimMode == .free, let d = freeAimDir else { return nil }
        return AngleSceneCalculator.bearingDeg(of: d)
    }

    /// v23 W3：特写显隐门（近区 ∧ 正在改瞄准）。
    private lazy var closeupGate: AimCloseupGate = {
        let gate = AimCloseupGate()
        gate.onSnapshotChange = { [weak self] snap in
            guard let self else { return }
            var current = snap
            current?.ghost = nil
            current?.contactMarker = nil
            current?.idealLine = nil
            self.closeupSnapshot = self.showsShotAssists ? current : nil
            if current != nil { self.refreshFreeAimPrediction() }
        }
        return gate
    }()

    /// 瞄准轮拖动生命周期（松手后按 sticky 窗口收起特写）。
    func setAimWheelDragging(_ active: Bool) {
        if active { scene.cancelPocketSelectionFeedback() }
        closeupGate.setDragging(active)
        isAimWheelDragging = active
        if !active {
            if p01AimSolvePending { recompute(debounceInterval: 0) }
            else if livePreviewActive { recompute(continuousPreview: true) }
        }
    }

    func setAimTableDragging(_ active: Bool) {
        if active { scene.cancelPocketSelectionFeedback() }
        closeupGate.setDragging(active, source: .table)
        isAimTableDragging = active
        if !active {
            if p01AimSolvePending {
                recompute(debounceInterval: 0)
            } else if livePreviewActive {
                // The P01 camera and the physical preview run together. On release,
                // request one more solve so the displayed route catches the last input.
                recompute(continuousPreview: true)
            }
        }
    }

    /// v23 W2：瞄准轮毫米口径增益（°/pt）——杠杆臂 = 母球→首碰球（空杆取前方最近球）。
    /// 桌面无其他球时回落旧固定档。
    var aimWheelDegreesPerPoint: Float {
        guard let cue = scene.allBallNodes[PositionPlayBall.cueKey], !cue.isHidden else {
            return AimWheelGain.defaultDegreesPerPoint
        }
        let balls: [(key: String, pos: SCNVector3)] = onTableKeys.compactMap { key in
            guard !PositionPlayBall.isCue(key),
                  let node = scene.allBallNodes[key], !node.isHidden else { return nil }
            return (key, node.position)
        }
        guard let lever = AngleSceneCalculator.aimLeverMeters(
            cue: cue.position, dir: freeAimDir, balls: balls
        ) else { return AimWheelGain.defaultDegreesPerPoint }
        return AimWheelGain.degreesPerPoint(distanceMeters: lever)
    }

    /// 自由模式微调瞄准角：`delta > 0` = 屏幕上顺时针（向右）旋转，与右侧角度齿轮「往上拖」一致。
    /// 自由模式瞄准相对调整（G13）：`delta > 0` = 屏幕顺时针（向右）旋转，同刻度齿轮「往上拖」。
    /// 台面空白处拖动（`onAimNudged`）与左缘刻度齿轮（`BTAimWheel`）共用本入口——均为对**当前**
    /// 瞄准方向的增量旋转（第一落点只选中不转向由手势层保证）；G14：微调期间不求解、停 0.5s 才求解。
    func nudgeFreeAim(byDegrees delta: Float) {
        nudgeFreeAim(byDegrees: delta, tableAimCamera: nil)
    }

    var canNudgeP01TableAim: Bool {
        guard cameraMode == .perspective3D, !temporaryTopDownActive, !isPlaying, !holdingRollingCamera, !isSequenceMode,
              let rig = scene.cameraRig, rig.p01AnchoredTransitions, !rig.overviewControlSelected else { return false }
        if isBreakMode { return rig.playerView == .firstPerson && breakRunner?.phase == .racked }
        return rig.playerView == .firstPerson || aimMode == .free
    }

    func nudgeP01TableFreeAim(byDegrees delta: Float) {
        guard canNudgeP01TableAim, delta.isFinite, delta != 0, let rig = scene.cameraRig else { return }
        if let runner = breakRunner, let cue = scene.cueBallNode, let base = runner.aimDir {
            let aim = AngleSceneCalculator.rotatedAim(base, byDegrees: delta)
            rig.followP01TableAim(cue: cue.position, aim: aim, fallbackStrike: {
                CueStroke.strikePosition(cue: cue.position, aim: aim, spinX: runner.spinX, spinY: runner.spinY)
            }) {
                runner.nudgeAim(byDegrees: delta)
            }
            return
        }
        nudgeFreeAim(byDegrees: delta, tableAimCamera: rig)
    }

    private func nudgeFreeAim(byDegrees delta: Float, tableAimCamera: CameraRig?) {
        guard !isPlaying, delta.isFinite, delta != 0 else { return }
        p01TargetCameraSelection = nil
        if scene.cameraRig?.usesSimpleCueCamera == true || scene.cameraRig?.usesP01Camera == true { cancelPendingSelectionCamera() }
        let previousSelection = selectionSnapshot
        defer { invalidateTwoViewContextForSelection(from: previousSelection) }
        scene.cancelPocketSelectionFeedback()
        selectionChangeDepth += 1
        defer {
            selectionChangeDepth -= 1
            if let tableAimCamera, let cue = scene.cueBallNode, !cue.isHidden, let aim = currentPlayerAim {
                let cuePosition = cue.position
                tableAimCamera.followP01TableAim(cue: cuePosition, aim: aim, fallbackStrike: {
                    CueStroke.strikePosition(cue: cuePosition, aim: aim, spinX: spinX, spinY: spinY)
                }) {
                    recompute(interactive: true, continuousPreview: usesContinuousTrajectoryPreview, adjustingAim: true)
                }
            } else {
                recompute(interactive: true, continuousPreview: usesContinuousTrajectoryPreview, adjustingAim: true)
            }
        }
        if usesShotComfortRanking { dailyManualSelection = true }
        if usesAutomaticPocketFallback && aimMode == .pocket {
            enterTemporaryFree("已调整方向，暂用自由模式", preservesSolvedDirection: true, automatic: false)
        }
        guard aimMode == .free else { return }
        let base = freeAimDir ?? defaultFreeAim() ?? SCNVector3(1, 0, 0)
        freeAimDir = AngleSceneCalculator.rotatedAim(base, byDegrees: delta)
        closeupGate.noteAimChanged()
        if tableAimCamera == nil { followManualCameraAim() }
    }

    /// The wheel changes business aim first; the camera only consumes that direction.
    func followManualCameraAim() {
        guard cameraMode == .perspective3D, !isPlaying, !temporaryTopDownActive,
              let rig = scene.cameraRig, rig.usesP01Camera,
              let cue = scene.cueBallNode, !cue.isHidden, let aim = currentPlayerAim else { return }
        cancelPendingSelectionCamera()
        rig.followSimpleAim(cue: cue.position,
            strike: CueStroke.strikePosition(cue: cue.position, aim: aim, spinX: spinX, spinY: spinY), aim: aim)
    }

    // MARK: - Free-aim overlay (T-P18-06/08：假想球 + 切角，纯几何逐帧)

    /// 刷新自由瞄准覆盖层：首碰预览（假想球贴目标球滑动）。
    /// 非自由模式 / 播放中 / 缺母球或方向时全部隐藏。轨迹线仍由后台 `simulateFree` 异步补齐。
    private struct FreeAimGeometryInput: Equatable {
        let cue: SIMD3<Float>
        let direction: SIMD3<Float>
        let keys: [String]
        let positions: [SIMD3<Float>]
        let radius: Float
        let halfLength: Double
        let halfWidth: Double
        let previouslyNear: Bool
    }
    private var freeAimGeometryInput: FreeAimGeometryInput?

    private func refreshFreeAimOverlay(showsIdealDirection: Bool = true) {
        let r = AngleSceneCalculator.ballRadius
        guard aimMode == .free, !isPlaying, !isBreakMode, !isSequenceMode,
              let cue = scene.allBallNodes[PositionPlayBall.cueKey], !cue.isHidden,
              let dir = freeAimDir else {
            scene.setIdealObjectLine(nil)
            freeAimGeometryInput = nil
            if freeAimContact != nil { freeAimContact = nil }
            closeupGate.reset()
            if aimMode == .free {
                scene.ghostBallNode?.isHidden = true
                scene.hideContactDot()
            }
            return
        }

        let balls: [(key: String, pos: SCNVector3)] = onTableKeys.compactMap { key in
            guard !PositionPlayBall.isCue(key),
                  let node = scene.allBallNodes[key], !node.isHidden else { return nil }
            return (key, node.position)
        }
        let extents = tableOuterHalfExtents
        let input = FreeAimGeometryInput(cue: SIMD3(cue.position.x, cue.position.y, cue.position.z),
            direction: SIMD3(dir.x, dir.y, dir.z), keys: balls.map(\.key),
            positions: balls.map { SIMD3($0.pos.x, $0.pos.y, $0.pos.z) }, radius: r,
            halfLength: extents.length, halfWidth: extents.width, previouslyNear: closeupGate.isNear)
        if freeAimGeometryInput != input {
            freeAimContact = AngleSceneCalculator.freeAimFirstContact(cue: cue.position, dir: dir, balls: balls)
            updateCloseup(cue: cue.position, dir: dir, balls: balls, ballRadius: r)
            freeAimGeometryInput = input
        }

        scene.setIdealObjectLine(nil)
        refreshFreeAimPrediction()
    }

    /// The loupe gate can emit independently of input and prediction callbacks.
    /// All three entry points apply the same completed physical snapshot.
    private func refreshFreeAimPrediction() {
        // A geometric ray remains useful for input proximity, but never supplies a predicted ghost.
        guard let cue = scene.cueBallNode, let solved = displayedPreviewShot else {
            scene.ghostBallNode?.isHidden = true
            scene.hideContactDot()
            closeupSnapshot?.ghost = nil
            closeupSnapshot?.contactMarker = nil
            closeupSnapshot?.cueSolidPath = []
            closeupSnapshot?.cueDashedPath = []
            return
        }
        if var snapshot = closeupSnapshot {
            // Keep the existing near/input visibility gate; only replace its allowed material.
            if scene.effectiveTrajectoryDetail == .minimal {
                let end = TrajectoryRenderer.directionLineEnd(cue: cue.position, direction: displayedDirection(for: solved.prediction), scene: scene)
                snapshot.aimLine = .init(start: CGPoint(x: CGFloat(cue.position.x), y: CGFloat(cue.position.z)),
                    end: CGPoint(x: CGFloat(end.x), y: CGFloat(end.z)))
                snapshot.cueSolidPath = []; snapshot.cueDashedPath = []
            } else {
                let route = solved.presentation.cueRoutePoints
                snapshot.aimLine = nil
                snapshot.cueSolidPath = route.solid
                snapshot.cueDashedPath = route.dashed
            }
            closeupSnapshot = showsShotAssists ? snapshot : nil
        }
        guard let impact = solved.presentation.firstCueImpact, let ghost = scene.ghostBallNode else {
            scene.ghostBallNode?.isHidden = true
            scene.hideContactDot()
            closeupSnapshot?.ghost = nil; closeupSnapshot?.contactMarker = nil
            return
        }
        ghost.position = impact.center
        ghost.isHidden = false
        let key = impact.ball == ShotInput.targetBallName ? solved.shot.targetKey : impact.ball
        if let target = impact.targetCenter ?? scene.allBallNodes[key]?.position {
            scene.updateContactDot(ghostCenter: impact.center, targetCenter: target)
        }
        if var snapshot = closeupSnapshot {
            snapshot.ghost = CGPoint(x: CGFloat(impact.center.x), y: CGFloat(impact.center.z))
            if let target = impact.targetCenter ?? scene.allBallNodes[key]?.position {
                snapshot.focus = CGPoint(x: CGFloat(target.x), y: CGFloat(target.z))
                snapshot.targetBallNumber = PositionPlayBall.number(for: key)
                snapshot.contactMarker = CGPoint(x: CGFloat((target.x + impact.center.x) / 2),
                    y: CGFloat((target.z + impact.center.z) / 2))
            }
            closeupSnapshot = showsShotAssists ? snapshot : nil
        }
    }

    /// v23 W3：与假想球/接触点**同源**的近区特写（自由模式），层集按本页实况：
    /// 瞄准线 + 假想球圈 + 接触点，无进球线/垂线（场景里也没有）。
    private func updateCloseup(
        cue: SCNVector3, dir: SCNVector3,
        balls: [(key: String, pos: SCNVector3)], ballRadius r: Float
    ) {
        let extents = tableOuterHalfExtents
        var result = AimCloseupBuilder.freeAim(
            cue: CGPoint(x: CGFloat(cue.x), y: CGFloat(cue.z)),
            direction: CGPoint(x: CGFloat(dir.x), y: CGFloat(dir.z)),
            balls: balls.map {
                AimCloseupBuilder.Ball(
                    pos: CGPoint(x: CGFloat($0.pos.x), y: CGFloat($0.pos.z)),
                    number: PositionPlayBall.number(for: $0.key))
            },
            ballRadius: CGFloat(r),
            railEnd: {
                let end = AngleSceneCalculator.rayToInnerRail(from: cue, dir: dir)
                return CGPoint(x: CGFloat(end.x), y: CGFloat(end.z))
            }(),
            halfLength: CGFloat(extents.length),
            halfWidth: CGFloat(extents.width),
            previouslyNear: closeupGate.isNear)
        let end = TrajectoryRenderer.directionLineEnd(cue: cue, direction: dir, scene: scene)
        result.snapshot?.aimLine = .init(start: CGPoint(x: CGFloat(cue.x), y: CGFloat(cue.z)),
            end: CGPoint(x: CGFloat(end.x), y: CGFloat(end.z)))
        closeupGate.update(result)
    }

    /// Select within the host’s legal set; opted-in pages rank the complete ball/pocket pair.
    private func autoSelectTarget(keepingCameraContext: Bool = false) {
        guard !practiceRequiresExplicitAim else { return }
        guard automaticRecommendationEnabled else { retainManualAim(); return }
        selectionSource = .automatic
        let previousSelection = selectionSnapshot
        selectionChangeDepth += 1
        defer {
            selectionChangeDepth -= 1
            let changed = previousSelection.target != selectedTargetKey || previousSelection.pocket != selectedPocketIndex
            pendingAutomaticPocketFeedback = aimMode == .pocket && selectedTargetKey != nil && selectedPocketIndex >= 0
                && (!usesAttackRecommendations || changed)
            if changed {
                if !keepingCameraContext {
                    invalidateTwoViewContextForSelection(from: previousSelection)
                    queueSelectionCamera()
                }
            }
        }
        scene.cancelPocketSelectionFeedback()
        guard let cue = scene.allBallNodes[PositionPlayBall.cueKey], !cue.isHidden else {
            selectedTargetKey = nil
            selectedPocketIndex = -1
            return
        }
        let tableTargets = Set(onTableKeys.filter { !PositionPlayBall.isCue($0) })
        let candidates = (legalAimTargets?(tableTargets) ?? tableTargets).intersection(tableTargets)
        if let target = practiceLockedTarget, candidates.contains(target), let pocket = practiceLockedPocket {
            selectedTargetKey = target
            applyDailyPocket(pocket, available: directPocketAssessment(pocket) != .unavailable)
            return
        }
        dailyManualSelection = false
        if preferredAimMode == .free {
            selectedTargetKey = candidates.sorted().min { distanceToCue($0, cue: cue.position) < distanceToCue($1, cue: cue.position) }
            selectedPocketIndex = -1
            if keepingCameraContext, p01SelectionCamera?.p01Snapshot?.state.view == .thirdPerson,
               let key = selectedTargetKey, let node = scene.allBallNodes[key] {
                setFreeAim(toward: node.position)
            }
            return
        }
        if usesShotComfortRanking {
            let preferred = previousSelection.target.map { (target: $0, pocket: previousSelection.pocket) }
            let best = DailyShotRecommendation.best(dailyCandidates(keys: candidates, forSelection: true),
                                                     preferred: preferred)
            selectedTargetKey = best?.targetKey ?? candidates.sorted().min {
                distanceToCue($0, cue: cue.position) < distanceToCue($1, cue: cue.position)
            }
            applyDailyPocket(best?.pocketIndex ?? -1, available: best != nil)
            return
        }
        selectedTargetKey = candidates.sorted().min { a, b in
            distanceToCue(a, cue: cue.position) < distanceToCue(b, cue: cue.position)
        }
        if selectedTargetKey != nil { selectBestPocket() }
        else { selectedPocketIndex = -1 }
    }

    private var recommendationBoard: [String: SIMD3<Float>] = [:]
    private var recommendationUsesComfort = false
    private var recommendationCache: [String: [DailyShotRecommendation.Candidate]] = [:]
    private var attackRecommendationCache: [String: [DailyShotRecommendation.Candidate]] = [:]

    // Recommendation reads only stable ball positions and bounded direct geometry.
    private func dailyCandidates(keys: Set<String>, forSelection: Bool = false) -> [DailyShotRecommendation.Candidate] {
        guard let cue = scene.allBallNodes[PositionPlayBall.cueKey], !cue.isHidden else { return [] }
        let balls = onTableKeys.compactMap { key -> (String, SCNVector3)? in
            guard !PositionPlayBall.isCue(key), let node = scene.allBallNodes[key], !node.isHidden else { return nil }
            return (key, node.position)
        }
        var board = Dictionary(uniqueKeysWithValues: balls.map { ($0.0, SIMD3($0.1.x, $0.1.y, $0.1.z)) })
        board[PositionPlayBall.cueKey] = SIMD3(cue.position.x, cue.position.y, cue.position.z)
        if board != recommendationBoard || recommendationUsesComfort != usesShotComfortRanking {
            recommendationBoard = board; recommendationUsesComfort = usesShotComfortRanking
            recommendationCache.removeAll()
            attackRecommendationCache.removeAll()
        }
        let targets = balls.filter { keys.contains($0.0) }
        if usesAttackRecommendations, forSelection, preferredAimMode == .pocket {
            var assessment = DefenseAttackAssessment()
            assessment.usePrecomputedWindows = true
            return targets.flatMap { key, target -> [DailyShotRecommendation.Candidate] in
                if let cached = attackRecommendationCache[key] { return cached }
                do {
                    let routes = try DailyShotRecommendation.attackCandidates(cue: cue.position, target: target,
                        targetKey: key, obstacles: balls.filter { $0.0 != key }.map { $0.1 },
                        surfaceY: surfaceY, assessment: &assessment)
                    attackRecommendationCache[key] = routes
                    return routes
                } catch {
                    // An interrupted search must not cache an incomplete recommendation.
                    return []
                }
            }
        }
        return targets.flatMap { key, target in
            if usesAttackRecommendations, let attack = attackRecommendationCache[key],
               let candidate = DailyShotRecommendation.best(attack.filter { $0.pocketIndex == selectedPocketIndex }) {
                return [candidate]
            }
            if let cached = recommendationCache[key] { return cached }
            let candidates: [DailyShotRecommendation.Candidate] = (0..<6).compactMap { index in
                let obstacles = balls.filter { $0.0 != key }.map { $0.1 }
                if usesShotComfortRanking {
                    return DailyShotRecommendation.candidate(cue: cue.position, target: target,
                        targetKey: key, pocketIndex: index, obstacles: obstacles, surfaceY: surfaceY)
                }
                return AngleSceneCalculator.dailyPocketCandidate(cue: cue.position, target: target,
                    targetKey: key, pocketIndex: index, obstacles: obstacles, surfaceY: surfaceY)
                    .map { DailyShotRecommendation.Candidate(legacy: $0) }
            }
            recommendationCache[key] = candidates
            #if DEBUG
            entryTiming["geometryEvaluations", default: 0] += 6
            #endif
            return candidates
        }
    }

    private func applyDailyPocket(_ index: Int, available: Bool) {
        selectedPocketIndex = index
        if usesAutomaticPocketFallback && preferredAimMode == .pocket {
            if available {
                let restoring = aimMode == .free
                temporaryFreeReason = nil
                aimMode = .pocket
                if restoring { onAimModeNotice?("进袋模式") }
            } else if let key = selectedTargetKey, let target = scene.allBallNodes[key] {
                setFreeAim(toward: target.position)
                enterTemporaryFree("未找到直进路线，暂用自由模式")
            }
        }
        updatePocketHighlights()
    }

    private func distanceToCue(_ key: String, cue: SCNVector3) -> Float {
        guard let node = scene.allBallNodes[key], !node.isHidden else { return .greatestFiniteMagnitude }
        return AngleSceneCalculator.horizontalDistance(cue, node.position)
    }

    /// Current straight-pot geometry; no physics result is inferred while a solve is pending.
    func isStraightPocketAvailable(_ index: Int) -> Bool {
        guard (0..<6).contains(index),
              let cue = scene.allBallNodes[PositionPlayBall.cueKey], !cue.isHidden,
              let targetKey = selectedTargetKey,
              let target = scene.allBallNodes[targetKey], !target.isHidden else { return false }
        let obstacles = onTableKeys.compactMap { key -> SCNVector3? in
            guard key != targetKey, !PositionPlayBall.isCue(key),
                  let node = scene.allBallNodes[key], !node.isHidden else { return nil }
            return node.position
        }
        return AngleSceneCalculator.dailyPocketCandidate(cue: cue.position, target: target.position,
            targetKey: targetKey, pocketIndex: index, obstacles: obstacles, surfaceY: surfaceY) != nil
    }

    private func directPocketAssessment(_ index: Int) -> AngleSceneCalculator.DirectPocketAssessment {
        guard let cue = scene.cueBallNode, !cue.isHidden,
              let key = selectedTargetKey, let target = scene.allBallNodes[key], !target.isHidden else { return .unavailable }
        let obstacles = onTableKeys.filter { $0 != key && !PositionPlayBall.isCue($0) }
            .compactMap { scene.allBallNodes[$0] }.filter { !$0.isHidden }.map { $0.position }
        return AngleSceneCalculator.directPocketAssessment(cue: cue.position, target: target.position,
            targetKey: key, pocketIndex: index, obstacles: obstacles, surfaceY: surfaceY)
    }

    /// Rank this target’s feasible pockets using the host policy, with optional free-aim fallback.
    private func selectBestPocket() {
        guard !isFormationEditing else { return }
        if let pocket = practiceLockedPocket {
            applyDailyPocket(pocket, available: directPocketAssessment(pocket) != .unavailable)
            return
        }
        guard !practiceRequiresExplicitAim, automaticRecommendationEnabled else { return }
        if selectionSource == .manualPair { selectionSource = .manualTarget }
        guard let targetKey = selectedTargetKey,
              let target = scene.allBallNodes[targetKey], !target.isHidden else { return }
        selectionChangeDepth += 1
        defer { selectionChangeDepth -= 1 }
        let candidates = dailyCandidates(keys: [targetKey], forSelection: true)
        let best: DailyShotRecommendation.Candidate?
        if usesShotComfortRanking {
            best = DailyShotRecommendation.best(candidates,
                preferred: (target: targetKey, pocket: selectedPocketIndex))
        } else {
            best = candidates.min { $0.targetPocketDistance < $1.targetPocketDistance }
        }
        applyDailyPocket(best?.pocketIndex ?? -1, available: best != nil)
    }

    func refreshPracticePresentation() { updatePocketHighlights(); topDownContentRevision &+= 1 }

    func clearPracticeAimSelection(preservingTarget: Bool = false) {
        lastCameraDecisionInput = nil
        guard practiceRequiresExplicitAim, !isPlaying else { return }
        invalidatePendingPredict()
        scene.cancelPocketSelectionFeedback()
        if !preservingTarget { selectedTargetKey = nil }
        selectedPocketIndex = -1
        recompute()
        refreshPracticePresentation()
    }

    private func updatePocketHighlights() {
        if practiceUsesPlanningRoles {
            scene.setPracticePocketRoles(current: practiceLockedPocket ?? selectedPocketIndex, next: continuationPocketIndex)
            return
        }
        if let continuationPocketIndex {
            scene.setPocketRoles(first: aimMode == .pocket ? selectedPocketIndex : nil,
                second: continuationPocketIndex, transientFirst: true, confirmsSelection: false)
            return
        }
        for (i, marker) in pocketMarkers.enumerated() {
            let targetVisible = selectedTargetKey.flatMap { scene.allBallNodes[$0] }.map { !$0.isHidden } ?? false
            let selected = aimMode == .pocket && !isBreakMode && targetVisible && i == selectedPocketIndex
            scene.setPocketHighlight(marker, style: selected ? .selected : .viable, confirmsSelection: false)
        }
    }

    // MARK: - Compute (background)

    /// 作废一切在途求解（清空等使旧解失效的路径调用）。
    private func invalidatePendingPredict() {
        p01AimSolvePending = false
        endLiveTrajectoryPreview()
        scene.cancelPocketSelectionFeedback()
        pendingAutomaticPocketFeedback = false
        cancelPendingSelectionCamera()
        p01TargetCameraSelection = nil
        cancelPowerRelease()
        predictCancellation?.cancel()
        predictGeneration += 1
        solveScheduler.cancel()
        predictRerunWanted = false
        isComputing = false
        bankAlternatives = []
        bankAlternativeIndex = 0
    }

    /// 预测调度 =「去抖 + 单飞 + 末班车」（瞄准预测性能优化 P3 + 求解去抖 G14）：
    /// 去抖窗口内只保留最新意图；在途任务跑完后若期间有过新请求，只用**最新** UI 状态补跑一次
    /// （丢弃中间态）。每日普通杆力度/方向走下方连续预览分支，其余保持去抖。一致性红线：`predictGeneration` 代际检查保留——任何最终上屏的解必对应最新一次
    /// intent。每日连续预览允许同盘面的稍早参数仅作变淡展示；可击球结果仍须完全匹配。
    ///
    /// - Parameter interactive: G14 语义。非连续预览宿主的 `true` = 连续交互（拖瞄准线/拖球/刻度轮微调）——
    ///   拖动过程中只保留纯几何预览（假想球/首碰点/瞄准线），停 0.5s（无新输入）后才触发求解；
    ///   每日连续预览在此之前分流为限频的完整物理求解。`false` = 离散变更（点选目标/袋口、参数微调），
    ///   按 ~20ms 快速触发（原手感）。
    func recompute(interactive: Bool = false, debounceInterval: TimeInterval? = nil,
                   continuousPreview: Bool = false, adjustingAim: Bool = false) {
        if isFormationEditing {
            invalidatePendingPredict(); clearTrajectory(); scene.hideAllVisualization(); scene.hideCueStick()
            isComputing = false; isFeasible = false; return
        }
        guard selectionChangeDepth == 0 else { return }
        p01AimSolvePending = false
        #if DEBUG
        entryTiming["solveRequests", default: 0] += 1
        #endif
        // Any new intent cancels an earlier release; the user must release the new gesture.
        updatePocketHighlights()
        if pendingAutomaticPocketFeedback {
            pendingAutomaticPocketFeedback = false
            scene.confirmPocketSelection(at: selectedPocketIndex)
        }
        // 序列模式（Q19.2④）：不做自由/袋口求解——逐杆预览与播放走专用状态机。
        guard !isPlaying, !isSequenceMode else { return }
        guard currentShotIntent() != nil else {
            // 信息不全 ⇒ 作废在途/待跑求解（红线：清空后绝不让旧解回填上屏）。
            invalidatePendingPredict()
            clearTrajectory()
            isFeasible = false
            solvedShot = nil
            let point = pendingManualTargetPosition
            lastAimDirection = scene.previewSelectionCue(toward: point, spinX: spinX, spinY: spinY)
            scene.setSelectionAimLine(toward: showsShotAssists ? point : nil)
            statusText = needsSetupHint()
            return
        }

        let immediateAimGeometry = adjustingAim && aimMode == .free && cameraMode == .perspective3D
            && !isBreakMode && scene.cameraRig?.p01AnchoredTransitions == true
        if continuousPreview, usesContinuousTrajectoryPreview, !isBreakMode {
            requestLiveTrajectoryPreview(preservingObservation: !adjustingAim)
            return
        }
        endLiveTrajectoryPreview()
        refreshFreeAimOverlay()
        predictCancellation?.cancel()
        predictGeneration += 1
        // A newer debounce must supersede an older queued rerun as well.
        predictRerunWanted = false
        if interactive {
            // 拖动中只做纯几何预览：清掉上一次求解的物理轨迹，避免与实时预览方向不一致的残影。
            p01AimSolvePending = immediateAimGeometry
            isComputing = immediateAimGeometry
            if immediateAimGeometry {
                isFeasible = false
                if !scene.closeupCuePath.isEmpty { scene.closeupCuePath = [] }
                if !scene.closeupObjectPaths.isEmpty { scene.closeupObjectPaths = [:] }
            }
            showGeometryPreviewOnly(preservingObservation: !adjustingAim)
        } else {
            isComputing = true
            showGeometryPreviewOnly(preservingObservation: !adjustingAim)
        }
        solveScheduler.schedule(interactive: interactive, delayOverride: debounceInterval) { [weak self] in
            self?.p01AimSolvePending = false
            self?.launchSolveIfIdle()
        }
    }

    /// Keep one complete preview on screen while coalescing input into one pending intent.
    /// Unlike discrete selection/board edits, new power/aim samples do not cancel in-flight work.
    private func requestLiveTrajectoryPreview(preservingObservation: Bool) {
        let context = cameraDecisionInput
        if livePreviewActive, livePreviewContext != context {
            endLiveTrajectoryPreview()
            clearTrajectory()
            closeupSnapshot = nil
        }
        if !livePreviewActive {
            livePreviewActive = true
            livePreviewContext = context
            livePreviewEpoch += 1
            predictCancellation?.cancel()
            livePreviewShot = solvedShot.flatMap { matchesPreviewContext($0) ? $0 : nil }
        }
        solveScheduler.cancel()
        predictGeneration += 1
        isComputing = true
        // Never let a preview (possibly one sample behind) become a playable shot.
        isFeasible = false
        if aimMode == .free { drawFreeAimPreviewLine(preservingObservation: preservingObservation) }
        refreshFreeAimOverlay()
        updatePreviewOpacity()
        scheduleLiveTrajectoryPreview()
    }

    private func scheduleLiveTrajectoryPreview() {
        guard livePreviewActive, !isPlaying else { return }
        if predictInFlight {
            predictRerunWanted = true
            return
        }
        guard livePreviewWork == nil else { return }
        let epoch = livePreviewEpoch
        let delay = max(0, Self.livePreviewInterval - (CACurrentMediaTime() - livePreviewLastStart))
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.livePreviewActive, self.livePreviewEpoch == epoch else { return }
            self.livePreviewWork = nil
            self.launchSolveIfIdle()
        }
        livePreviewWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func endLiveTrajectoryPreview() {
        livePreviewEpoch += 1
        livePreviewActive = false
        livePreviewContext = nil
        livePreviewWork?.cancel()
        livePreviewWork = nil
        livePreviewShot = nil
        updatePreviewOpacity()
    }

    /// Leaving/backgrounding must also invalidate a queued preview and late callbacks.
    private var authoringSuspended = false
    func suspendAuthoringActivity() {
        guard !authoringSuspended else { return }
        authoringSuspended = true
        memoryDragging = false
        let wasPlaying = isPlaying
        strokeGeneration = UUID()
        cancelPendingSelectionCamera()
        cancelPowerRelease()
        cancelTemporaryTopDown()
        scene.hideCueStick()
        if isSequenceMode {
            hardStopSequence()
            isSequenceMode = false
            if let restore = recordedSequencePreviewRestore {
                recordedSequencePreviewRestore = nil
                restoreEditingState(restore)
                applyBoard(restore.board, cuePose: .unchanged)
                scene.railInventory.restore(restore.rails)
            }
        } else if replayReturnContext != nil {
            // A replay is only a temporary presentation, including when interrupted.
            scene.railInventory.cancelPlayback()
            finishPlayback()
        } else if wasPlaying {
            scene.allBallNodes.values.forEach { $0.removeAllActions() }
            scene.railInventory.cancelPlayback()
            ShotAudioScheduler.shared.cancel()
            isPlaying = false
            if let shot = lastShot {
                applyBoard(shot.before, cuePose: .unchanged)
                scene.railInventory.restore(lastShotBeforeRails)
                if let poses = lastShotBeforePoses { scene.restoreBallPoses(poses) }
            }
        }
        scene.cameraRig?.suspendP01Motion()
        cameraTransitionBusy = false
        cancelInteractiveTrajectoryPreview()
    }

    func resumeAuthoringActivity() {
        guard authoringSuspended else { return }
        authoringSuspended = false
        if restoreP01SolvedShot(solvedShot) { return }
        recompute(continuousPreview: usesContinuousTrajectoryPreview)
    }

    func cancelInteractiveTrajectoryPreview() {
        isAimWheelDragging = false
        isAimTableDragging = false
        invalidatePendingPredict()
        clearTrajectory()
        closeupSnapshot = nil
    }

    /// G14 拖动中的纯几何预览：保留 `refreshFreeAimOverlay` 刚刷新的假想球/接触点，
    /// 自由模式补一条闭式瞄准线（cue→假想球，空杆延伸到库边）并同步摆杆（C4）；清掉待物理求解的旧轨迹。
    private func showGeometryPreviewOnly(preservingObservation: Bool) {
        scene.ghostBallNode?.isHidden = true
        scene.hideContactDot()
        closeupSnapshot = nil
        scene.clearResultNodes(nodes: &trajectoryNodes)
        if aimMode == .free {
            drawFreeAimPreviewLine(preservingObservation: preservingObservation)
        } else {
            scene.setFreeAimPreviewLine(nil)
            if !isPowerDragging, let cue = scene.cueBallNode, !cue.isHidden,
               let key = selectedTargetKey, let target = scene.allBallNodes[key], !target.isHidden,
               let candidate = dailyCandidates(keys: [key]).first(where: { $0.pocketIndex == selectedPocketIndex }) {
                let ghost = AngleSceneCalculator.ghostBallPosition(targetBall: target.position,
                    pocket: candidate.aim, ballRadius: AngleSceneCalculator.ballRadius)
                let dx = ghost.x - cue.position.x, dz = ghost.z - cue.position.z
                let length = hypotf(dx, dz)
                if length > 0.000001 {
                    let aim = SCNVector3(dx / length, 0, dz / length)
                    lastAimDirection = aim
                    // The geometric address is provisional; no predicted collision exists yet.
                    presentTargetCue(strike: CueStroke.strikePosition(cue: cue.position,
                        aim: aim, spinX: spinX, spinY: spinY), aim: aim,
                        preservingObservation: preservingObservation)
                    return
                }
            }
            scene.ghostBallNode?.isHidden = true
            scene.hideContactDot()
            if isPowerDragging, let solved = solvedShot,
               !solved.shot.isFree,
               solved.shot.targetKey == selectedTargetKey,
               solved.shot.pocket == ShotIntent.pocketId(for: selectedPocketIndex),
               matchesCurrentBoard(solved.before) {
                // Power invalidates the trajectory, not the current address.
                // Reapply through the normal aiming path so strike access and
                // spin correction still govern whether the cue can be shown.
                updateCueStickAiming(solved.prediction, preservingObservation: preservingObservation)
            } else {
                scene.hideCueStick()
            }
        }
    }

    private func matchesCurrentBoard(_ snapshot: BoardSnapshot) -> Bool {
        // Custom layouts may repeat a key. Preserve the snapshot's last-write semantics.
        if customBallKeys != nil {
            let current = currentSnapshot().onTable
            return current.count == snapshot.onTable.count && snapshot.onTable.allSatisfy { key, point in
                guard let actual = current[key] else { return false }
                return actual.x == point.x && actual.y == point.y
            }
        }

        // Standard onTableKeys is a subset of the unique PositionPlayBall.allKeys.
        // Matching each visible key and the total count establishes exact equality.
        var count = 0
        for key in onTableKeys {
            guard let actual = visibleBoardPoint(for: key) else { continue }
            guard let expected = snapshot.onTable[key],
                  actual.x == expected.x, actual.y == expected.y else { return false }
            count += 1
        }
        return count == snapshot.onTable.count
    }

    /// Update the current shaft direction independently of asynchronous physical routes.
    private func refreshFreeAimDirectionLine() {
        guard aimMode == .free, showsShotAssists,
              !usesContinuousTrajectoryPreview || scene.effectiveTrajectoryDetail == .minimal || displayedPreviewShot == nil,
              let cue = scene.cueBallNode, !cue.isHidden, let dir = freeAimDir else {
            scene.setFreeAimPreviewLine(nil)
            return
        }
        let end = TrajectoryRenderer.directionLineEnd(cue: cue.position, direction: dir, scene: scene)
        scene.setFreeAimPreviewLine(.init(
            start: CGPoint(x: CGFloat(cue.position.x), y: CGFloat(cue.position.z)),
            end: CGPoint(x: CGFloat(end.x), y: CGFloat(end.z))))
    }

    /// Current input drives the cue; a completed physical route owns the other detail modes.
    private func drawFreeAimPreviewLine(preservingObservation: Bool = true) {
        guard aimMode == .free,
              let cue = scene.allBallNodes[PositionPlayBall.cueKey], !cue.isHidden,
              let dir = freeAimDir else {
            scene.hideCueStick()
            return
        }
        refreshFreeAimDirectionLine()
        // C4 / D-v19-3：预览线同现杆，实时跟随 `freeAimDir`。
        lastAimDirection = dir
        if correctCueSpinIfNeeded(aim: dir) { return }
        presentTargetCue(strike: CueStroke.strikePosition(cue: cue.position, aim: dir, spinX: spinX, spinY: spinY),
                         aim: dir, preservingObservation: preservingObservation)
    }

    /// 去抖到期后的发射口（主线程）：空闲即按**当前**UI 状态起后台求解；在途则只记「末班车」标记。
    private func launchSolveIfIdle() {
        guard !isPlaying else { return }
        if predictInFlight {
            predictRerunWanted = true
            return
        }
        guard let intent = currentShotIntent() else { return }
        let before = currentSnapshot()
        let shot = intent
        let y = surfaceY
        let gen = predictGeneration
        let previewEpoch = livePreviewActive ? livePreviewEpoch : nil
        if previewEpoch != nil { livePreviewLastStart = CACurrentMediaTime() }
        let cancellation = PredictionCancellation()
        predictCancellation = cancellation
        predictInFlight = true
        isComputing = true   // 交互 idle 触发路径：求解真正开始时才亮出计算态（拖动预览期为 false）
        let queuedAt = CACurrentMediaTime()
        #if DEBUG
        let previewDelay = previewSolveDelayForTesting
        #endif
        predictQueue.async { [weak self] in
            #if DEBUG
            if previewDelay > 0 { Thread.sleep(forTimeInterval: previewDelay) }
            #endif
            let solveStart = CACurrentMediaTime()
            // Predict only the committed shot. Never enumerate other targets or
            // silently replace direct aim with bank/kick alternatives.
            let resolvedPred = cancellation.isCancelled ? nil : PositionPlayShotSolver.solve(
                before: before, shot: shot, surfaceY: y, cancellation: cancellation)
            let directEnd = CACurrentMediaTime()
            let solveEnd = CACurrentMediaTime()
            DispatchQueue.main.async {
                guard let self else { return }
                let delivery = CACurrentMediaTime()
                #if DEBUG
                self.entryTiming["queueMs"] = (solveStart - queuedAt) * 1000
                self.entryTiming["directMs"] = (directEnd - solveStart) * 1000
                self.entryTiming["bankMs"] = (solveEnd - directEnd) * 1000
                self.entryTiming["mainQueueMs"] = (delivery - solveEnd) * 1000
                self.entryTiming["completedSolves", default: 0] += 1
                for kind in ["shotPrediction", "physicalRecommendation", "bankSearch"] {
                    self.entryTiming[kind + "Calls"] = Double(cancellation.workCounts[kind, default: 0])
                }
                #endif
                self.predictInFlight = false
                self.predictCancellation = nil
                // 末班车：在途期间来过新请求 ⇒ 用最新状态补跑（本结果 gen 已过期，下方代际检查自然丢弃）。
                if self.predictRerunWanted {
                    self.predictRerunWanted = false
                    if self.livePreviewActive { self.scheduleLiveTrajectoryPreview() }
                    else { self.launchSolveIfIdle() }
                }
                // Preview and current may both consume this completion. Keep one lazy memo.
                let completed = resolvedPred.map { SolvedShot(before: before, shot: shot, prediction: $0) }
                if let previewEpoch, self.livePreviewActive,
                   self.livePreviewEpoch == previewEpoch, !cancellation.isCancelled,
                   !self.isPlaying, self.matchesCurrentBoard(before),
                   let preview = completed, preview.prediction.feasible, preview.prediction.hasFinalTableState {
                    // The branch above already checked the same immutable before snapshot.
                    guard self.matchesPreviewSelection(preview.shot) else { return }
                    self.livePreviewShot = preview
                    #if DEBUG
                    self.entryTiming["livePreviewDeliveries", default: 0] += 1
                    if self.isPowerDragging || self.isAimWheelDragging {
                        self.entryTiming["livePreviewDuringDrag", default: 0] += 1
                    }
                    #endif
                    if self.predictGeneration != gen {
                        self.drawTrajectory(preview)
                        self.refreshFreeAimOverlay(showsIdealDirection: false)
                        self.updatePreviewOpacity()
                        if self.temporaryTopDownActive { self.topDownContentRevision &+= 1 }
                    }
                }
                guard self.predictGeneration == gen, !self.isPlaying else { return }
                self.isComputing = false
                guard let completed else {
                    self.livePreviewShot = nil
                    self.clearTrajectory()
                    self.closeupSnapshot = nil
                    self.cancelPowerRelease()
                    self.isFeasible = false
                    self.solvedShot = nil
                    self.bankAlternatives = []
                    self.bankAlternativeIndex = 0
                    self.statusText = self.needsSetupHint()
                    if self.p01TargetCameraSelection?.needsAlignment == true { self.p01TargetCameraSelection = nil }
                    return
                }
                self.bankAlternatives = []
                self.bankAlternativeIndex = 0
                self.applySolvedShot(completed, bankCatalog: [], bankIndex: 0)
                #if DEBUG
                self.entryTiming["applyMs"] = (CACurrentMediaTime() - delivery) * 1000
                #endif
            }
        }
    }

    /// 翻袋备选「下一解」（目录循环；直击成功时目录为空，按钮禁用）。
    func nextBankAlternative() {
        guard canCycleBankAlternatives, let solved = solvedShot else { return }
        let next = (bankAlternativeIndex + 1) % bankAlternatives.count
        bankAlternativeIndex = next
        let bank = bankAlternatives[next]
        var shot = solved.shot
        shot.spinX = Double(bank.spinX)
        shot.spinY = Double(bank.spinY)
        isPresentingBankAlternative = true
        spinX = shot.spinX
        spinY = shot.spinY
        isPresentingBankAlternative = false
        applySolvedShot(SolvedShot(before: solved.before, shot: shot, prediction: bank.prediction),
                        bankCatalog: bankAlternatives, bankIndex: next)
    }

    /// 当前 UI 状态 → 作者意图。nil = 信息不全（缺母球/目标/袋口/瞄准方向）。
    private func currentShotIntent() -> PlannedShot? {
        guard let cueNode = scene.allBallNodes[PositionPlayBall.cueKey], !cueNode.isHidden else { return nil }
        let context = PlannedShot.SelectionContext(prefersPocketAssist: preferredAimMode == .pocket,
            isManual: dailyManualSelection, requestedTargetKey: selectedTargetKey,
            requestedPocketIndex: selectedPocketIndex >= 0 ? selectedPocketIndex : nil,
            temporaryFreeReason: temporaryFreeReason, selectionSource: selectionSource)
        switch aimMode {
        case .pocket:
            guard let targetKey = selectedTargetKey,
                  let targetNode = scene.allBallNodes[targetKey], !targetNode.isHidden,
                  selectedPocketIndex >= 0,
                  let pocketId = ShotIntent.pocketId(for: selectedPocketIndex) else { return nil }
            let candidate = usesShotComfortRanking ? dailyCandidates(keys: [targetKey])
                .first(where: { $0.pocketIndex == selectedPocketIndex }) : nil
            return PlannedShot(targetKey: targetKey, pocket: pocketId,
                               velocity: velocity, spinX: spinX, spinY: spinY, selectionContext: context,
                               pocketAim: candidate.map { AngleSceneCalculator.sceneToNormalized(position: $0.aim) }
                                   .map { CanvasPoint(x: Double($0.x), y: Double($0.y)) })
        case .free:
            guard let dir = freeAimDir else { return nil }
            return PlannedShot(targetKey: "", pocket: "",
                               velocity: velocity, spinX: spinX, spinY: spinY,
                               freeAim: PositionPlayShotSolver.canvasDirection(fromScene: dir), selectionContext: context)
        }
    }

    private func needsSetupHint() -> String {
        if scene.allBallNodes[PositionPlayBall.cueKey]?.isHidden ?? true { return "请先把母球摆上桌" }
        switch aimMode {
        case .pocket:
            if selectedTargetKey == nil { return "点选一颗目标球" }
            if selectedPocketIndex < 0 { return "点击袋口选择目标袋" }
            return "从下方球库摆球，点选目标球与袋口"
        case .free:
            return "点击桌面 / 球 / 袋口设定瞄准方向"
        }
    }

    // Prediction delivery updates feedback/trajectory only; it must not select a target,
    // choose a pocket, or switch aiming mode because of a miss or scratch.
    func applySolvedShot(_ solved:SolvedShot,bankCatalog:[BankEngineSolution]=[],bankIndex:Int=0) {
        livePreviewShot = livePreviewActive && solved.prediction.feasible && solved.prediction.hasFinalTableState ? solved : nil
        solvedShot=solved
        apply(solved,bankCatalog:bankCatalog,bankIndex:bankIndex)
    }

    private func apply(
        _ solved: SolvedShot,
        bankCatalog: [BankEngineSolution] = [],
        bankIndex: Int = 0
    ) {
        let pred = solved.prediction
        let generation = predictGeneration
        defer {
            // A finished prediction can arrive while the last shot's camera drag is still held.
            // Keep its matching selection until release presents the resolved shaft.
            if generation == predictGeneration, p01TargetCameraSelection?.needsAlignment == true,
               !(holdingRollingCamera && isFeasible && pred.hasFinalTableState) {
                p01TargetCameraSelection = nil
            }
            restoreP01ReplayViewAfterPrediction()
            if temporaryTopDownActive { topDownContentRevision &+= 1 }
        }
        if pred.feasible && !pred.hasFinalTableState {
            isFeasible = false
            solvedShot = nil
            bankAlternatives = []
            bankAlternativeIndex = 0
            objectPocketed = false
            cuePocketed = false
            clearTrajectory()
            scene.hideCueStick()
            lastAimDirection = nil
            statusText = "本次模拟未完成，请调整击球参数后重试"
            return
        }
        isFeasible = pred.feasible
        cutAngleDeg = pred.cutAngleDeg
        refreshSelectionRing()

        guard pred.feasible else {
            if mergedEditNeedsCamera {
                mergedEditNeedsCamera = false
                onAimSelectionNotice?("当前线路不可用，请重新选择目标球或袋口")
            }
            objectPocketed = false
            cuePocketed = false
            if bankCatalog.isEmpty, DirectPotBankFallback.shouldAttemptBank(afterDirect: pred) {
                statusText = "当前直进预测不可用，可调整方向或切换自由模式"
            } else {
                statusText = pred.infeasibleReason.isEmpty ? "当前角度无法进袋" : pred.infeasibleReason
            }
            clearTrajectory()
            scene.hideCueStick()
            lastAimDirection = nil
            if aimMode == .free {
                refreshFreeAimOverlay()
                drawFreeAimPreviewLine()
            }
            return
        }

        objectPocketed = pred.objectPocketed
        cuePocketed = pred.cuePocketed
        statusText = makeStatus(pred, bankCatalog: bankCatalog, bankIndex: bankIndex)
        #if DEBUG
        let trajectoryStart = CACurrentMediaTime()
        #endif
        drawTrajectory(solved)
        #if DEBUG
        entryTiming["trajectoryMs"] = (CACurrentMediaTime() - trajectoryStart) * 1000
        let cueStart = CACurrentMediaTime()
        #endif
        refreshObservationCameraContext()
        updateCueStickAiming(pred, resolvingSelection: true)
        if mergedEditNeedsCamera, !temporaryTopDownActive {
            mergedEditNeedsCamera = false
            requestPlayerView(.thirdPerson)
        }
        if scene.cameraRig?.usesTwoViewCameraControls == true {
            enterPendingSelectionCamera()
        } else if pendingCameraTarget == selectedTargetKey, pendingCameraTarget != nil {
            pendingCameraTarget = nil
            requestPlayerView(.thirdPerson, focusTarget: scene.cameraRig?.usesShotAwareCamera == true)
        }
        #if DEBUG
        entryTiming["cueUpdateMs"] = (CACurrentMediaTime() - cueStart) * 1000
        #endif
        // 轨迹重绘会先 hideAllVisualization（连带假想球）；自由模式重新亮出首碰覆盖层。
        if aimMode == .free { refreshFreeAimOverlay(showsIdealDirection: false) }
        updatePreviewOpacity()
    }

    /// Z1 副标题保持中性（T-P18-49 失误态去重）：母球进袋由 Z2 红 pill
    /// （`scratchPill`）唯一承担，副标题只描述轨迹/进球事实，状态不出现两次。
    private func makeStatus(
        _ p: ShotPrediction,
        bankCatalog: [BankEngineSolution] = [],
        bankIndex: Int = 0
    ) -> String {
        if let solved = solvedShot, solved.shot.isFree {
            let potted = p.pocketedBalls.filter { $0 != ShotInput.cueBallName }
            if !potted.isEmpty {
                let labels = potted.map { PositionPlayBall.shortLabel(for: $0) }.joined(separator: "、")
                return "自由球 · \(labels) 号进袋"
            }
            return "自由球轨迹已就绪"
        }
        if bankCatalog.indices.contains(bankIndex) {
            return DirectPotBankFallback.statusSummary(
                bankCatalog[bankIndex], index: bankIndex, total: bankCatalog.count)
        }
        if usesShotComfortRanking, p.hasCombinationRoute { return "传球路线 · 轨迹已就绪" }
        if p.objectPocketed { return "进袋 · 母球走位已就绪" }
        if let hint = obstacleBlockHint() { return hint }
        return "未进袋（试试加大力度或换角度更小的袋口）"
    }

    /// 启发式提示（非判定）：进球线 / 瞄准线走廊内有其它球（球心距线 < 2R 必然相撞）时给出原因。
    private func obstacleBlockHint() -> String? {
        guard let solved = solvedShot, !solved.shot.isFree else { return nil }
        let pred = solved.prediction
        guard let cuePt = solved.before.onTable[PositionPlayBall.cueKey],
              let targetPt = solved.before.onTable[solved.shot.targetKey] else { return nil }
        let cue = PositionPlayShotSolver.scenePoint(cuePt, surfaceY: surfaceY)
        let target = PositionPlayShotSolver.scenePoint(targetPt, surfaceY: surfaceY)
        let blockDist = 2 * AngleSceneCalculator.ballRadius
        for (key, pt) in solved.before.onTable
        where key != PositionPlayBall.cueKey && key != solved.shot.targetKey {
            let p = PositionPlayShotSolver.scenePoint(pt, surfaceY: surfaceY)
            let dCueLine = ShotPredictor.segmentPointDistanceXZ(a: cue, b: pred.ghost, p: p)
            let dPotLine = ShotPredictor.segmentPointDistanceXZ(a: target, b: pred.pocketAimPoint, p: p)
            if min(dCueLine, dPotLine) < blockDist {
                return "未进袋 · \(PositionPlayBall.shortLabel(for: key)) 号球挡住线路（已如实模拟）"
            }
        }
        return nil
    }

    // MARK: - Trajectory drawing

    private func drawTrajectory(_ solved: SolvedShot) {
        let p = solved.prediction
        // Replace the completed snapshot as one scene transaction. Minimal free aim
        // keeps its retained input node instead of alternating with an older solve.
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        defer { SCNTransaction.commit() }
        clearTrajectory()
        let shot = solved.shot
        // Both input modes consume the same current prediction and actual cue impact.
        TrajectoryRenderer.draw(
            completed: solved.presentation,
            options: .positionPlay,
            context: .init(
                prediction: p,
                targetKey: shot.targetKey,
                pocket: shot.isFree ? nil : shot.pocket,
                surfaceY: surfaceY,
                showGhost: true,
                showLines: showsShotAssists && !usesCurrentFreeAimLine
            ),
            scene: scene,
            into: &trajectoryNodes
        )
        if usesCurrentFreeAimLine { refreshFreeAimDirectionLine() }
        if showsShotAssists, scene.effectiveTrajectoryDetail == .minimal, let cue = p.cuePath.first {
            scene.closeupCuePath = [cue, TrajectoryRenderer.directionLineEnd(cue: cue, direction: displayedDirection(for: p), scene: scene)]
        } else {
            scene.closeupCuePath = showsShotAssists ? DailyCloseupTrajectory.protectedCuePath(p, detail: scene.effectiveTrajectoryDetail) : []
        }
    }

    private func clearTrajectory() {
        scene.clearResultNodes(nodes: &trajectoryNodes)
        scene.hideAllVisualization()
    }

    #if DEBUG && targetEnvironment(simulator)
    // The 420 ms visual pulse can finish before XCTest receives its next snapshot.
    @Published private(set) var observedTablePulse: (serial: Int, key: String)?
    private static let recordsTablePulses = ProcessInfo.processInfo.arguments.contains("-3dDrag.probe")
        && ProcessInfo.processInfo.arguments.contains("-snakePractice.paletteProbe")
    #endif

    /// 点击球库中「已在桌上」的球时，对应桌上球做一次放大→恢复脉冲，提示其位置（#5a）。
    func pulseTableBall(_ key: String) {
        guard !isPlaying, let node = scene.allBallNodes[key], !node.isHidden else { return }
        TableBallPulse.pulse(node)
        #if DEBUG && targetEnvironment(simulator)
        if Self.recordsTablePulses {
            observedTablePulse = ((observedTablePulse?.serial ?? 0) + 1, key)
        }
        #endif
    }

    /// 选中环已移除（线语言 v2，条 12.3）：假想球圈 + 进球线已明确标示选中目标球，
    /// 绿色选中环属重复信息。保留方法名兜底清理历史节点，避免调用点大改。
    func refreshSelectionRing() {
        scene.clearResultNodes(nodes: &selectionNodes)
    }

    @discardableResult
    private func correctCueSpinIfNeeded(aim: SCNVector3) -> Bool {
        guard !isPlaying, !isSequenceMode,
              let point = scene.correctedCueSpin(aim: aim, spinX: spinX, spinY: spinY) else { return false }
        correctingCueSpin = true
        spinX = point.x; spinY = point.y
        correctingCueSpin = false
        // Keep an active continuous preview while submitting the corrected intent.
        recompute(continuousPreview: livePreviewActive)
        return true
    }

    // MARK: - Cue stick aiming aid

    private func updateCueStickAiming(_ p: ShotPrediction, resolvingSelection: Bool = false,
                                    preservingObservation: Bool = false) {
        // The predicted ball path can turn immediately after contact. Keep the
        // manually set shaft direction when its matching prediction arrives.
        guard !isPlaying, p.feasible,
              let cue = scene.allBallNodes[PositionPlayBall.cueKey], !cue.isHidden else {
            scene.hideCueStick()
            lastAimDirection = nil
            return
        }
        let aim = p.cueStrikeDirection
        lastAimDirection = aim
        if correctCueSpinIfNeeded(aim: aim) { return }
        // Establish the P01 connector before the cue-pose refresh publishes its new shaft.
        if scene.cameraRig?.usesP01Camera == true { enterPendingSelectionCamera() }
        let node = scene.cueStick?.rootNode
        let from = node?.presentation.transform
        let wasVisible = node?.isHidden == false
        node?.removeAction(forKey: "aimTransition")
        presentTargetCue(strike: strikePosition(cue: cue.position), aim: aim, resolvingSelection: resolvingSelection,
                         preservingObservation: preservingObservation)
        if pendingCameraTarget != nil, wasVisible, let node, let from, !UIAccessibility.isReduceMotionEnabled {
            let position = node.position, angles = node.eulerAngles
            node.transform = from
            let action = SCNAction.group([.move(to: position, duration: 0.95),
                .rotateTo(x: CGFloat(angles.x), y: CGFloat(angles.y), z: CGFloat(angles.z),
                          duration: 0.95, usesShortestUnitArc: true)])
            action.timingMode = .easeInEaseOut
            node.runAction(action, forKey: "aimTransition")
        }
    }

    private func presentTargetCue(strike: SCNVector3, aim: SCNVector3, resolvingSelection: Bool = false,
                                  preservingObservation: Bool = false) {
        if cameraDecisionActionDepth > 0, let rig = p01SelectionCamera {
            // Refresh the preview without moving the visible camera before the
            // completed action submits its single transition from the old pose.
            _ = rig.updateP01TargetCue(resolved: false, align: false, preservePose: true, animated: false) {
                scene.updateCueStick(cueBallPosition: strike, aimDirection: aim)
            }
            return
        }
        guard let request = p01TargetCameraSelection, let rig = scene.cameraRig,
              selectedTargetKey == request.target else {
            if resolvingSelection || preservingObservation,
               let rig = p01SelectionCamera, rig.preservesP01SideView {
                // Parameter edits draw a provisional shaft before their prediction
                // arrives. Both updates retain the player's visible observation;
                // explicit table/wheel aiming still follows its own input path.
                _ = rig.updateP01TargetCue(resolved: true, align: true, preservePose: true, animated: false) {
                    scene.updateCueStick(cueBallPosition: strike, aimDirection: aim)
                }
                return
            }
            scene.updateCueStick(cueBallPosition: strike, aimDirection: aim)
            return
        }
        let resolved = resolvingSelection
            && currentSolvedShotForDisplay?.shot.selectionContext?.requestedTargetKey == request.target
        let align = resolved && request.needsAlignment && cameraMode == .perspective3D && !temporaryTopDownActive
        let result = rig.updateP01TargetCue(resolved: resolved, align: align,
            preservePose: request.preservesVisiblePose || rig.twoViewRequestRevision != request.cameraRevision
                || request.decisionInput.map { $0 != cameraDecisionInput } == true,
            animated: !UIAccessibility.isReduceMotionEnabled, returnToThirdPerson: request.returnToThirdPerson) {
            scene.updateCueStick(cueBallPosition: strike, aimDirection: aim)
        }
        switch result {
        case .aligned: p01TargetCameraSelection = nil
        case .preserved: p01TargetCameraSelection?.needsAlignment = false
        case nil: break
        }
    }

    /// 击球时球杆中心位置（含加塞横向偏移）。
    private func strikePosition(cue: SCNVector3) -> SCNVector3 {
        guard let aim = lastAimDirection else { return cue }
        return CueStroke.strikePosition(cue: cue, aim: aim, spinX: spinX, spinY: spinY)
    }

    // MARK: - Strike (#10 运杆 + 击球)

    func play() {
        guard !isFormationEditing else { return }
        guard !isViewingAuthoringInitial else { return }
        guard !(isGuidedTryout && canReplay) else { return }
        scene.cancelPocketSelectionFeedback()
        guard !isPlaying, !isSequenceMode, !isComputing, !cameraTransitionBusy, !temporaryTopDownActive,
              !isPowerDragging, !isAimWheelDragging,
              let solved = currentSolvedShotForDisplay, solved.prediction.feasible, solved.prediction.hasFinalTableState,
              let recorder = solved.prediction.recorder, solved.prediction.duration > 0.05,
              let cueNode = scene.allBallNodes[PositionPlayBall.cueKey], !cueNode.isHidden
        else { return }
        let aim = solved.prediction.cueStrikeDirection
        guard scene.permitsCueStrike(aim:aim,spinX:spinX,spinY:spinY) else {
            statusText = CueStrikeAccess.unavailableMessage
            return
        }


        guard practiceCanStartShot?() != false else { return }
        let observationA = scene.cameraRig?.observesCloth == true ? ShotReplayCamera.capture(in: scene) : nil
        boardMemory.save()
        onShotWillStart?()
        let generation = UUID()
        strokeGeneration = generation
        lastShotBeforeRails = scene.railInventory.snapshot()
        lastShot = (solved.before, solved.shot)
        lastShotSelection = selectionSnapshot
        let beforePoses = scene.captureBallPoses()
        lastShotBeforePoses = beforePoses
        lastPlaybackContext = (solved.before, beforePoses, solved.shot, solved.prediction, observationA ?? ShotReplayCamera.capture(in: scene))
        canPlayback = false
        lastShotWasRecorded = false
        canReplay = false
        isPlaying = true
        scene.clearResultNodes(nodes: &selectionNodes)   // 播放时隐藏选中环
        refreshFreeAimOverlay()                          // 播放时隐藏瞄准手柄/首碰预览
        statusText = "运杆…"

        lastAimDirection = aim
        let strikePos = CueStroke.strikePosition(cue: cueNode.position, aim: aim,
            spinX: solved.shot.spinX, spinY: solved.shot.spinY)
        let clearancePlayback = TrajectoryPlayback(
            recorder: recorder, surfaceY: surfaceY + AngleSceneCalculator.ballRadius
        )
        scene.runCueStroke(
            strikePosition: strikePos, aim: aim, velocity: Float(solved.shot.velocity),
            clearanceProbe: { clearancePlayback.allBallCentersByName(at: Float($0)) }
        ) { [weak self] in
            guard let self, self.strokeGeneration == generation, self.isPlaying else { return }
            self.launchBalls(solved: solved, recorder: recorder)
        }
    }

    /// 触球瞬间：收杆、清线，按真实轨迹回放全部球体。
    private func launchBalls(solved: SolvedShot, recorder: TrajectoryRecorder) {
        let generation = strokeGeneration
        shotCameraRequestRevision = scene.cameraRig?.twoViewRequestRevision
        let cameraRevision = shotCameraRequestRevision
        if !scene.usesDailyPerspective, scene.cameraRig?.usesP01Camera != true {
            cameraTransitionBusy = scene.transitionPlayerCameraForShot(aim: solved.prediction.cueStrikeDirection)
        }
        if cameraMode == .perspective3D, let cue = scene.cueBallNode {
            scene.cameraRig?.beginP01RollingShot(cue: cue.position, aim: solved.prediction.cueStrikeDirection,
                                                 automaticPlan: solved.prediction.ordinaryShotCameraPlan,
                waitsForSettlement: solved.prediction.ordinaryShotCameraPlan.map { $0.time >= solved.prediction.duration } == true)
        }
        statusText = "击球中…"
        clearTrajectory()
        // 收杆不在此处：触球后球杆继续减速跟杆 + 停留一拍再消失（由 `runCueStroke` 接管）。

        let yLevel = surfaceY + AngleSceneCalculator.ballRadius
        let playback = scene.shotPlayback(recorder: recorder, surfaceY: yLevel, prediction: solved.prediction)
        let speed: Float = 1.0
        // G15：播到引擎自然静止（不做 0.07 感知截断），球停止前无最后一跳/瞬移。
        let settle = playback.duration

        var completionDuration: TimeInterval = 0
        var cueAction: SCNAction?
        for key in onTableKeys {
            guard let node = scene.allBallNodes[key], !node.isHidden else { continue }
            let name = PositionPlayShotSolver.predName(boardKey: key, shot: solved.shot)
            let action = playback.action(for: node, ballName: name, speed: speed,
                                         removeOnPocket: false, maxSimTime: settle,
                                         onSimulationTimeApplied: scene.cameraRig?.ordinaryShotCameraTimeObserver(ballName: name))
            completionDuration = max(completionDuration, action?.duration ?? 0)
            if key == PositionPlayBall.cueKey {
                cueAction = action
            } else if let action {
                node.runAction(action)
            }
        }

        // Spatial actions already include capture presentation; wait for every ball.
        let hasLegacyCapture = solved.prediction.pocketedBalls.contains {
            playback.collectionOpacity(ballName: $0, time: 0) == nil
        }
        if hasLegacyCapture { completionDuration += TrajectoryPlayback.pocketSettleDuration + 0.1 }
        if let cueAction, let cueNode = scene.allBallNodes[PositionPlayBall.cueKey] {
            var actions = [cueAction, SCNAction.wait(duration: completionDuration)]
            if scene.usesDailyPerspective, scene.cameraRig?.usesP01Camera != true,
               scene.cameraRig?.playerView == .firstPerson {
                // Follow the accepted shot's playback clock, never the prediction's pot flag.
                // Free aim has no nominated target, so use its first object-ball capture.
                let capture = solved.prediction.events.filter { event in
                    guard case .pocket(let ball, _) = event.kind else { return false }
                    return solved.shot.isFree ? ball != ShotInput.cueBallName : ball == ShotInput.targetBallName
                }.min { $0.time < $1.time }
                if let capture {
                    let origin = cueNode.position
                    let strikeDirection = solved.prediction.cueStrikeDirection
                    actions.append(.sequence([
                        .wait(duration: TimeInterval(capture.time) / Double(speed)),
                        .run { [weak self] _ in
                            Task { @MainActor in
                                guard let self, self.isPlaying, self.strokeGeneration == generation,
                                      !self.observedRollingShot else { return }
                                if let rig = self.scene.cameraRig, rig.usesTwoViewCameraControls,
                                   rig.twoViewRequestRevision != cameraRevision { return }
                                self.cameraTransitionBusy = self.scene.transitionPlayerCameraForShot(
                                    aim: strikeDirection, from: origin)
                            }
                        }
                    ]))
                }
            }
            cueNode.runAction(.group(actions)) { [weak self] in
                Task { @MainActor in
                    guard let self, self.isPlaying, self.strokeGeneration == generation else { return }
                    self.finishStrike()
                }
            }
            // 音效在全部球体动画挂载后起播：避免（首杆冷启动 / 中途开音效）时
            // 音频引擎冷启动阻塞主线程，抢在球体动画挂载之前，使跟杆先于球推进。
            ShotAudioScheduler.shared.play(prediction: solved.prediction)
        } else {
            finishStrike()
        }
    }

    /// 击球动画结束（ADR-P11-04）：桌面**前进为新真相**——进袋球离场回库、母球停在走位终点；
    /// 录制中则自动把这一杆记入序列；随后自动选中下一杆（距母球最近目标球 + 最近可进袋袋口）。
    private func finishStrike() {
        let settlement = scene.cameraRig?.takeOrdinaryShotCameraSettlement()
        defer { scene.cameraRig?.completeOrdinaryShotCameraSettlement(settlement) }
        scene.railInventory.finishPlayback()
        scene.invalidatePerspectiveView()
        ShotAudioScheduler.shared.cancel()
        guard let solved = solvedShot else {
            isPlaying = false
            return
        }
        // A miss still stands up at settlement. The cue's live position may have moved
        // (or scratched), so match the first-person reference against this shot's origin.
        if scene.usesDailyPerspective, scene.cameraRig?.usesP01Camera != true, !observedRollingShot,
           scene.cameraRig?.usesTwoViewCameraControls != true
             || scene.cameraRig?.twoViewRequestRevision == shotCameraRequestRevision,
           let origin = solved.before.onTable[PositionPlayBall.cueKey] {
            let cue = AngleSceneCalculator.normalizedToScene(
                point: CGPoint(x: origin.x, y: origin.y), surfaceY: surfaceY)
            cameraTransitionBusy = scene.transitionPlayerCameraForShot(
                aim: solved.prediction.cueStrikeDirection, from: cue) || cameraTransitionBusy
        }
        let yLevel = surfaceY + AngleSceneCalculator.ballRadius
        let potted = Set(solved.prediction.pocketedBalls.map { boardKey(forPredName: $0, shot: solved.shot) })

        for key in onTableKeys {
            guard let node = scene.allBallNodes[key] else { continue }
            if node.parent == nil { scene.rootNode.addChildNode(node) }
            TableBallPulse.restore(node)
            node.removeAllActions()
            if potted.contains(key) {
                node.isHidden = true
                node.opacity = 1
            } else {
                node.isHidden = false
                node.opacity = 1
                let predName = PositionPlayShotSolver.predName(boardKey: key, shot: solved.shot)
                if let p = solved.prediction.finalPositions[predName] {
                    node.position = SCNVector3(p.x, yLevel, p.z)
                }
            }
        }

        refreshOnTableKeys()

        // 录制中自动记一杆（#11），消费 solvedShot 上下文，与 UI 选中态解耦。
        if isRecording {
            appendRecordedStep(solved: solved, potted: potted)
            lastShotWasRecorded = true
        }

        // 在结算回调和下一杆预览前恢复输入。此时 isPlaying 仍为 true，不触发中途重算。
        spinX = 0
        spinY = 0
        if resetsVelocityAfterShot { velocity = ShotTuning.defaultVelocity }

        isPlaying = false
        canReplay = true
        canPlayback = true
        scene.hideCueStick()
        clearTrajectory()
        if !holdingRollingCamera, settlement == nil { settleP01CameraOnCurrentCue(preservingVisiblePose: observedRollingShot) }

        settlingObservation = scene.cameraRig?.observesCloth == true
        defer { if settlingObservation { finishClothObservation() } }
        // 规则裁决（条 15.10）：把本杆物理事实交给宿主（自由击球页喂规则引擎）。
        onShotSettled?(makeShotFacts(solved: solved, potted: potted))
        onCommittedPracticeShot?(solved)
        // The tryout user observes this exact result, then explicitly retries or changes step.
        if isGuidedTryout { return }

        // Reuse only the next archived input. The scene already holds the new engine rest.
        if isRecording, let index = authoringTemplateStepIndex,
           let template = followingShotTemplate {
            restoreShotParams(template.steps[index].shot)
            if let target = selectedTargetKey, !onTableKeys.contains(target) {
                selectedTargetKey = nil
            }
            recompute()
            return
        }

        // A planned continuation has priority over the ordinary automatic recommendation.
        if onPracticeReadyForNextShot?() == true { return }

        recommendTargetAfterShot()
    }

    /// The host has settled the balls and updated its legal target set.
    func recommendTargetAfterShot() {
        let rig = scene.cameraRig
        selectionSource = .automatic
        selectedTargetKey = nil
        let keepContext = rig?.p01AnchoredTransitions == true
        autoSelectTarget(keepingCameraContext: keepContext)
        if keepContext && !settlingObservation { frameP01AutomaticSelection(returnToThirdPerson: automaticRecommendationEnabled || observedRollingShot) }
        recompute()
    }

    private func frameP01AutomaticSelection(returnToThirdPerson: Bool = false) {
        if let rig = p01SelectionCamera, let target = selectedTargetKey {
            // A sole rule-eligible ball may be populated even with recommendations off.
            // Leave the break camera for an explicit player selection in that case.
            guard automaticRecommendationEnabled || (!returnToThirdPerson && rig.p01Snapshot?.state.watchingBreak != true) else { return }
            cancelPendingSelectionCamera()
            if returnToThirdPerson, !holdingRollingCamera,
               let cue = scene.cueBallNode, !cue.isHidden,
               let node = scene.allBallNodes[target], !node.isHidden,
               let aim = aimMode == .free ? freeAimDir : p01Bearing(from: cue.position, toward: node.position) {
                let accepted = requestPlayerView(.thirdPerson, aimOverride: aim, resetThirdPerson: true,
                                                 turnPace: .selection120)
                // Free aim already is the final shaft direction. Delivery must not
                // reset the same view a second time; a held observation still defers.
                if accepted, aimMode == .free { p01TargetCameraSelection = nil; return }
            }
            p01TargetCameraSelection = .init(target: target, cameraRevision: rig.twoViewRequestRevision,
                                             preservesVisiblePose: !returnToThirdPerson && rig.preservesP01SideView,
                                             returnToThirdPerson: returnToThirdPerson)
        }
    }

    private func settleP01CameraOnCurrentCue(preservingVisiblePose: Bool = false) {
        guard cameraMode == .perspective3D, !isSequenceMode, replayReturnContext == nil,
              let rig = scene.cameraRig, rig.p01AnchoredTransitions,
              let cue = scene.cueBallNode, !cue.isHidden else { return }
        cancelPendingSelectionCamera()
        p01TargetCameraSelection = nil
        rig.settleP01Cue(at: cue.position, preservingVisiblePose: preservingVisiblePose)
    }

    /// 从预测结果提取规则引擎所需的物理事实（球名统一映射回桌面球键）。
    private func makeShotFacts(solved: SolvedShot, potted: Set<String>) -> ShotFacts {
        var facts = ShotFacts.extract(events: solved.prediction.events, cueName: ShotInput.cueBallName,
            tableKeys: Set(solved.before.onTable.keys), pocketed: potted,
            key: { boardKey(forPredName: $0, shot: solved.shot) })
        if practiceRequiresExplicitAim, onShotSettled != nil {
            let expected = Set(solved.before.onTable.keys).subtracting(potted)
            var rest: [String: SIMD2<Float>] = [:]
            for (name, position) in solved.prediction.finalPositions {
                let key = boardKey(forPredName: name, shot: solved.shot)
                if expected.contains(key), position.x.isFinite, position.z.isFinite {
                    rest[key] = SIMD2(position.x, position.z)
                }
            }
            if solved.prediction.hasFinalTableState, Set(rest.keys) == expected { facts.scoringRest = rest }
        }
        facts.cueStartedBehindHeadString = (solved.before.onTable[PositionPlayBall.cueKey]?.x ?? 0) > 0.75
        let firstTime = solved.prediction.events.first { event in
            if case .ballBall(let a, let b) = event.kind { return a == ShotInput.cueBallName || b == ShotInput.cueBallName }
            return false
        }?.time ?? 0
        facts.cueCrossedHeadStringBeforeContact = solved.prediction.recorder?.framesByBallName[ShotInput.cueBallName]?.contains {
            $0.time <= firstTime && $0.position.x < AngleSceneCalculator.innerLength / 4
        } ?? false
        return facts
    }

    // MARK: - Recording (#11)

    /// 开始录制：以当前桌面为开局快照开一条新序列，此后每次击球自动记为一杆。
    func startRecording() {
        guard !isPlaying, !isRecording else { return }
        rerecordingStepIndex = nil
        followingShotTemplate = nil
        singleShotLandingReference = nil
        sequence = PositionPlaySequence(name: sequence.name, initial: currentSnapshot())
        isRecording = true
        lastShotWasRecorded = false
    }

    /// 结束录制。返回录到的序列（无任何击球时返回 nil）。
    func stopRecording() -> PositionPlaySequence? {
        guard isRecording else { return nil }
        isRecording = false
        followingShotTemplate = nil
        singleShotLandingReference = nil
        return sequence.steps.isEmpty ? nil : sequence
    }

    private func appendRecordedStep(solved: SolvedShot, potted: Set<String>) {
        let pred = solved.prediction
        let before = solved.before

        var afterDict: [String: CanvasPoint] = [:]
        for key in before.onTable.keys where !potted.contains(key) {
            let predN = PositionPlayShotSolver.predName(boardKey: key, shot: solved.shot)
            if let p = pred.finalPositions[predN] {
                let n = AngleSceneCalculator.sceneToNormalized(position: p)
                afterDict[key] = CanvasPoint(x: Double(n.x), y: Double(n.y))
            } else {
                afterDict[key] = before.onTable[key]
            }
        }

        var step = SequenceStep(
            before: before, shot: solved.shot, after: BoardSnapshot(onTable: afterDict),
            potted: Array(potted),
            cuePocketed: pred.cuePocketed, objectPocketed: pred.objectPocketed,
            recordedDirection: pred.recordedDirection,
            analysis: ShotAnalysis.make(prediction: pred, shot: solved.shot, before: before, surfaceY: scene.surfaceY)
        )
        if let index = rerecordingStepIndex, rerecordingScope == .singleStep,
           sequence.steps.indices.contains(index) {
            step.note = sequence.steps[index].note
        }
        if let index = rerecordingStepIndex {
            // Commit the completed engine result. Failed shots/cancel preserve the archive.
            guard sequence.steps.indices.contains(index) else { return }
            if rerecordingScope == .singleStep {
                recordedRailsBefore.removeValue(forKey: sequence.steps[index].id)
                sequence.steps[index] = step
                lastSingleRerecordedStepID = step.id
            } else {
                for discarded in sequence.steps[index...] { recordedRailsBefore.removeValue(forKey: discarded.id) }
                sequence.steps.replaceSubrange(index..., with: [step])
                lastSingleRerecordedStepID = nil
            }
            rerecordingStepIndex = nil
        } else {
            sequence.steps.append(step)
            lastSingleRerecordedStepID = nil
        }
        recordedRailsBefore[step.id] = lastShotBeforeRails
        sequence.updatedAt = Date()
    }

    // MARK: - Replay / clear / reset

    /// 重打（#1/#7）：把桌面退回上一杆「击打前」，并恢复该杆的全部击打参数
    /// （目标球/目标袋口/速度/打点/瞄准模式与方向）；录制中一并撤回刚录的那杆。
    ///
    /// **可连续点击逐杆回退**：录制中每次撤回序列末杆并退到其击打前；只要序列里还有杆，
    /// `canReplay` 保持 true，可一路退回到第一杆击打前（= 开局球形）。
    func replayCurrent() {
        guard !isPlaying else { return }
        if let index = rerecordingStepIndex {
            if beginRerecording(at: index, scope: rerecordingScope) {
                scene.remindTargetPocket(at: selectedPocketIndex)
            }
            return
        }
        if isRecording, let index = lastSingleRerecordedStepIndex {
            if beginRerecording(at: index, scope: .singleStep) {
                scene.remindTargetPocket(at: selectedPocketIndex)
            }
            return
        }
        if isRecording, let last = sequence.steps.last {
            sequence.steps.removeLast()
            sequence.updatedAt = Date()
            // 回退后「上一杆」变为序列新末杆（供再次重打 / 回上一杆球形）。
            // 刚撤回的这一杆若是本会话真实击出的，其击打前姿态可考；再往前的杆没有。
            let beforePoses = lastShotBeforePoses
            lastShot = sequence.steps.last.map { ($0.before, $0.shot) }
            lastShotBeforePoses = nil
            lastShotWasRecorded = lastShot != nil
            canReplay = !sequence.steps.isEmpty
            restoreShotParams(last.shot)
            applyBoard(last.before)
            scene.railInventory.restore(recordedRailsBefore.removeValue(forKey: last.id) ?? lastShotBeforeRails)
            lastShotBeforeRails = sequence.steps.last.flatMap { recordedRailsBefore[$0.id] } ?? PocketRailSnapshot()
            if let beforePoses { scene.restoreBallPoses(beforePoses) }
            updatePocketHighlights()
            scene.remindTargetPocket(at: selectedPocketIndex)
            return
        }
        // 未录制：单级回退（lastShot 一杆缓存）。
        guard let last = lastShot else { return }
        let savedSelection = lastShotSelection
        let pilotSolved = scene.cameraRig?.usesP01Camera == true ? lastPlaybackContext.map {
            SolvedShot(before: $0.before, shot: $0.shot, prediction: $0.prediction)
        } : nil
        let perspectiveView = lastPlaybackContext?.perspectiveView
        let aim = lastPlaybackContext?.prediction.cueStrikeDirection
        let beforePoses = lastShotBeforePoses
        lastShotWasRecorded = false
        lastShot = nil
        lastShotSelection = nil
        lastShotBeforePoses = nil
        canReplay = false
        canPlayback = false
        lastPlaybackContext = nil
        restoreShotParams(last.shot)
        if let savedSelection { restoreSelection(savedSelection) }
        applyBoard(last.before)
        scene.railInventory.restore(lastShotBeforeRails)
        if let beforePoses { scene.restoreBallPoses(beforePoses) }
        restoreP01SolvedShot(pilotSolved)
        // Undo restores the shot's board and its view together. Re-solving the
        // next shot must not leave the restored cue outside the old camera.
        if let perspectiveView {
            if scene.cameraRig?.usesP01Camera == true { cancelPendingSelectionCamera() }
            scene.restorePerspectiveView(perspectiveView)
            preserveP01CameraThroughPendingPrediction()
        } else if cameraMode == .perspective3D, let aim, let cue = scene.cueBallNode {
            scene.discardSavedPerspectiveView()
            scene.cameraRig?.enterAiming(cueBallPosition: cue.position, targetDirection: aim)
        }
        updatePocketHighlights()
        scene.remindTargetPocket(at: selectedPocketIndex)
    }

    // MARK: - Playback（回放上一杆，布局规范 v2 条 18 / 条 15.7）

    /// 上一杆完整回放上下文。与「重打」不同：回放**不改变**桌面真相——退回击打前重播动画，
    /// 播完回到当前局面（after），参数/选中态/序列都不动。
    private var lastShotBeforeRails = PocketRailSnapshot()
    private var replayReturnContext: (board: BoardSnapshot, poses: BallPoseSnapshot,
                                      rails: PocketRailSnapshot)?
    private var replayCamera = ShotReplayCamera()
    private var replayReturnSolvedShot: SolvedShot?

    /// A pure retry/replay restores the actual committed solution along with its camera.
    /// Recommending the same pocket again can choose another mouth point. Reuse only
    /// when the exact board and current user inputs still match; never re-aim the business layer.
    @discardableResult
    func restoreP01SolvedShot(_ saved: SolvedShot?) -> Bool {
        guard scene.cameraRig?.usesP01Camera == true, !isPlaying,
              let saved, matchesCurrentBoard(saved.before), let intent=currentShotIntent(),
              saved.shot.targetKey == intent.targetKey, saved.shot.pocket == intent.pocket,
              saved.shot.velocity == intent.velocity,
              saved.shot.spinX == intent.spinX, saved.shot.spinY == intent.spinY,
              saved.shot.freeAim?.x == intent.freeAim?.x,
              saved.shot.freeAim?.y == intent.freeAim?.y else { return false }
        invalidatePendingPredict()
        applySolvedShot(saved)
        return true
    }
    private var pendingP01ReplayView: (prediction: Int, context: UUID, revision: UInt64,
                                       view: CameraRig.PerspectiveState)?

    /// Replay restores the visible camera immediately. Its queued prediction may refresh
    /// the cue shaft later; that refresh must not replace the saved observation pose.
    func preserveP01CameraThroughPendingPrediction() {
        guard isComputing, let rig=scene.cameraRig, rig.usesP01Camera else { return }
        pendingP01ReplayView=(predictGeneration,strokeGeneration,rig.twoViewRequestRevision,rig.capturePerspectiveState())
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-v67.cameraBaseline") {
            print("v67 replay pending prediction=\(predictGeneration) eye=\(String(describing:rig.p01Snapshot?.pose.eye))")
        }
        #endif
    }

    private func restoreP01ReplayViewAfterPrediction() {
        guard let pending=pendingP01ReplayView else { return }
        pendingP01ReplayView=nil
        guard !isPlaying, pending.prediction==predictGeneration, pending.context==strokeGeneration,
              let rig=scene.cameraRig, rig.usesP01Camera,
              pending.revision==rig.twoViewRequestRevision else { return }
        scene.restorePerspectiveView(pending.view)
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-v67.cameraBaseline") {
            print("v67 replay prediction restored eye=\(String(describing:rig.p01Snapshot?.pose.eye))")
        }
        #endif
    }
    private var recordedRailsBefore: [UUID: PocketRailSnapshot] = [:]
    private var lastPlaybackContext: (before: BoardSnapshot, beforePoses: BallPoseSnapshot, shot: PlannedShot, prediction: ShotPrediction, perspectiveView: CameraRig.PerspectiveState?)?
    @Published private(set) var canPlayback = false

    /// 回放上一杆击打过程（复用 `TrajectoryPlayback`，画面=物理）。
    func replayLastShot() {
        boardMemory.save()
        guard !isPlaying, !isBreakMode, !temporaryTopDownActive,
              let ctx = lastPlaybackContext,
              let recorder = ctx.prediction.recorder, ctx.prediction.duration > 0.05 else { return }
        replayCamera.begin(in: scene)
        let generation = UUID()
        strokeGeneration = generation
        cancelPendingSelectionCamera()
        // 回放不改变桌面真相：当前局面的姿态也要原样带回（球停稳后贴纸不得再动）。
        replayReturnContext = (currentSnapshot(), scene.captureBallPoses(),
                               scene.railInventory.snapshot())
        replayReturnSolvedShot = scene.cameraRig?.usesP01Camera == true ? currentSolvedShotForDisplay : nil
        isPlaying = true
        scene.clearResultNodes(nodes: &selectionNodes)
        refreshFreeAimOverlay()
        clearTrajectory()
        statusText = "回放上一杆…"

        // 摆回击打前（不动选中态/参数——isPlaying 下 place/recompute 的求解结果会被丢弃）。
        // 姿态同样回击打前，回放积分出的终态才与实打一致。
        scene.hideAllBalls()
        for (key, pt) in ctx.before.onTable { place(key: key, normalized: pt) }
        scene.restoreBallPoses(ctx.beforePoses)
        scene.railInventory.restore(lastShotBeforeRails)
        refreshOnTableKeys()

        guard let cueNode = scene.allBallNodes[PositionPlayBall.cueKey], !cueNode.isHidden else {
            finishPlayback()
            return
        }
        let aim = ctx.prediction.cueStrikeDirection
        replayCamera.showShot(ctx.perspectiveView, in: scene, aim: aim)
        let strikePos = CueStroke.strikePosition(cue: cueNode.position, aim: aim, spinX: ctx.shot.spinX, spinY: ctx.shot.spinY)
        let clearancePlayback = TrajectoryPlayback(
            recorder: recorder, surfaceY: surfaceY + AngleSceneCalculator.ballRadius
        )
        // C7：静止瞄准短定格（0～0.2s）后直接运杆；禁止出杆前 `hideCueStick` 闪帧。
        lastAimDirection = aim
        scene.updateCueStick(cueBallPosition: strikePos, aimDirection: aim)
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 100_000_000)
            guard let self, self.isPlaying, self.strokeGeneration == generation else { return }
            self.scene.runCueStroke(
                strikePosition: strikePos, aim: aim, velocity: Float(ctx.shot.velocity),
                clearanceProbe: { clearancePlayback.allBallCentersByName(at: Float($0)) }
            ) { [weak self] in
                guard let self, self.isPlaying, self.strokeGeneration == generation else { return }
                self.runPlaybackAnimation(
                    ctx: (ctx.before, ctx.shot, ctx.prediction), recorder: recorder,
                    generation: generation
                )
            }
        }
    }

    private func runPlaybackAnimation(
        ctx: (before: BoardSnapshot, shot: PlannedShot, prediction: ShotPrediction),
        recorder: TrajectoryRecorder,
        generation: UUID
    ) {
        guard isPlaying, strokeGeneration == generation else { return }
        let yLevel = surfaceY + AngleSceneCalculator.ballRadius
        let playback = scene.shotPlayback(recorder: recorder, surfaceY: yLevel, prediction: ctx.prediction)
        let settle = playback.duration   // G15：播到引擎自然静止（不做感知截断）

        var completionDuration: TimeInterval = 0
        var cueAction: SCNAction?
        for key in onTableKeys {
            guard let node = scene.allBallNodes[key], !node.isHidden else { continue }
            let name = PositionPlayShotSolver.predName(boardKey: key, shot: ctx.shot)
            let action = playback.action(for: node, ballName: name, speed: 1.0,
                                         removeOnPocket: false, maxSimTime: settle)
            completionDuration = max(completionDuration, action?.duration ?? 0)
            if key == PositionPlayBall.cueKey {
                cueAction = action
            } else if let action {
                node.runAction(action)
            }
        }
        let hasLegacyCapture = ctx.prediction.pocketedBalls.contains {
            playback.collectionOpacity(ballName: $0, time: 0) == nil
        }
        if hasLegacyCapture { completionDuration += TrajectoryPlayback.pocketSettleDuration + 0.1 }
        if let cueAction, let cueNode = scene.allBallNodes[PositionPlayBall.cueKey] {
            cueNode.runAction(.group([cueAction, .wait(duration: completionDuration)])) { [weak self] in
                Task { @MainActor in
                    guard let self, self.isPlaying, self.strokeGeneration == generation else { return }
                    self.finishPlayback()
                }
            }
            ShotAudioScheduler.shared.play(prediction: ctx.prediction)
        } else {
            finishPlayback()
        }
    }

    /// 回放收尾：清动画、恢复当前局面（after，位置 + 姿态），重新求解。
    private func finishPlayback() {
        guard let context = replayReturnContext else { return }
        replayReturnContext = nil
        let savedSolution=replayReturnSolvedShot
        replayReturnSolvedShot=nil
        ShotAudioScheduler.shared.cancel()
        for key in availableBallKeys {
            guard let node = scene.allBallNodes[key] else { continue }
            if node.parent == nil { scene.rootNode.addChildNode(node) }
            TableBallPulse.restore(node)
            node.removeAllActions()
            node.opacity = 1
        }
        isPlaying = false
        scene.hideCueStick()
        applyBoard(context.board, cuePose: .unchanged)
        scene.restoreBallPoses(context.poses)
        scene.railInventory.restore(context.rails)
        restoreP01SolvedShot(savedSolution)
        cancelPendingSelectionCamera()
        replayCamera.finish(in: scene)
        preserveP01CameraThroughPendingPrediction()
        updatePocketHighlights()
    }

    /// 回到上一杆击打前的球形以便**临时再追加一杆**：恢复桌面与该杆参数，但**不删除**已录的那一杆
    /// （区别于 `replayCurrent()` 的「重打＝删末杆＋退回」）。`lastShot`/`canReplay`/`stepCount` 不变，
    /// 退回后再次击球将**追加**新的一杆、与已录的并存（允许从同一局面分叉补打）。
    /// Keeps every recorded shot and returns to the last shot's start for another appended shot.
    @discardableResult
    func restorePreviousBoardForAppending() -> Bool {
        guard isRecording, !isPlaying, !isSequencePlaying, !isViewingAuthoringInitial,
              !sequence.steps.isEmpty else { return false }
        followingShotTemplate = nil
        singleShotLandingReference = nil
        // A pending rerecord must not turn the next shot into a replacement.
        if rerecordingStepIndex != nil || lastShot == nil { resumeSequenceAppending() }
        restorePreviousBoard()
        return true
    }

    func restorePreviousBoard() {
        guard !isPlaying, let last = lastShot else { return }
        restoreShotParams(last.shot)
        if let lastShotSelection { restoreSelection(lastShotSelection) }
        applyBoard(last.before)
        if let poses = lastShotBeforePoses { scene.restoreBallPoses(poses) }
        scene.railInventory.restore(lastShotBeforeRails)
        updatePocketHighlights()
    }

    /// 恢复一杆的全部击打参数（速度/打点/瞄准模式与方向或目标球+袋口）。
    /// 先恢复参数再 `applyBoard`：applyBoard 见目标球已选中且袋口有效不会触发自动重选，
    /// 最终 recompute 用恢复后的完整状态求解。
    private func restoreShotParams(_ shot: PlannedShot) {
        selectionChangeDepth += 1
        defer { selectionChangeDepth -= 1 }
        scene.cancelPocketSelectionFeedback()
        defer { updatePocketHighlights() }
        velocity = shot.velocity
        spinX = shot.spinX
        spinY = shot.spinY
        if shot.isFree {
            aimMode = .free
            if let canvasAim = shot.freeAim {
                freeAimDir = PositionPlayShotSolver.sceneDirection(fromCanvas: canvasAim)
            }
        } else {
            aimMode = .pocket
            selectedTargetKey = shot.targetKey
            selectedPocketIndex = ShotIntent.pocketIndex(for: shot.pocket) ?? -1
        }
        if let context = shot.selectionContext {
            preferredAimMode = context.prefersPocketAssist ? .pocket : .free
            temporaryFreeReason = context.temporaryFreeReason
            selectionSource = context.selectionSource ?? (context.isManual ? .manualPair : .automatic)
            dailyManualSelection = context.isManual
            selectedTargetKey = context.requestedTargetKey
            selectedPocketIndex = context.requestedPocketIndex ?? -1
        } else {
            preferredAimMode = shot.isFree ? .free : .pocket
            temporaryFreeReason = nil
            dailyManualSelection = true
            selectionSource = .manualPair
        }
    }

    /// 重置整条序列与桌面（回到默认球形）。录制中则丢弃录制。
    func resetAll() {
        guard !isPlaying else { return }
        scene.cameraRig?.resetClothForNewBoard()
        authoringInitialReturn = nil
        isViewingAuthoringInitial = false
        scene.railInventory.clear()
        lastShotBeforeRails = PocketRailSnapshot()
        recordedRailsBefore.removeAll()
        scene.invalidatePerspectiveView()
        isRecording = false
        lastShot = nil
        lastShotSelection = nil
        lastShotBeforePoses = nil
        lastShotWasRecorded = false
        canReplay = false
        canPlayback = false
        lastPlaybackContext = nil
        rerecordingStepIndex = nil
        followingShotTemplate = nil
        singleShotLandingReference = nil
        sequence = PositionPlaySequence(name: sequence.name)
        scene.hideAllBalls()
        applyDefaultLayout()
    }

    /// 清空桌面（不留任何球），便于从零自由摆球。录制中则丢弃录制。
    func clearTable() {
        guard !isPlaying else { return }
        scene.cameraRig?.resetClothForNewBoard()
        authoringInitialReturn = nil
        isViewingAuthoringInitial = false
        scene.invalidatePerspectiveView()
        isRecording = false
        lastShot = nil
        lastShotSelection = nil
        lastShotBeforePoses = nil
        lastShotWasRecorded = false
        canReplay = false
        canPlayback = false
        lastPlaybackContext = nil
        rerecordingStepIndex = nil
        if !sequence.steps.isEmpty { sequence = PositionPlaySequence(name: sequence.name) }
        invalidatePendingPredict()
        scene.hideAllBalls()
        selectedTargetKey = nil
        selectedPocketIndex = -1
        refreshOnTableKeys()
        refreshFreeAimOverlay()
        clearTrajectory()
        scene.hideCueStick()
        solvedShot = nil
        isFeasible = false
        statusText = needsSetupHint()
        cutAngleDeg = nil
    }

    /// 把一个桌面快照应用到场景（隐藏全部 → 显示快照里的球），并恢复编排求解。
    /// - Parameter cuePose: 母球姿态——重打默认 `.home`；载入新局 `.reseat`；回放收尾 `.unchanged`。
    private func applyBoard(_ snapshot: BoardSnapshot,
                            cuePose: CueBallPosePolicy = .home) {
        scene.invalidatePerspectiveView()
        scene.hideAllBalls()
        for (key, pt) in snapshot.onTable {
            place(key: key, normalized: pt,
                  cuePose: PositionPlayBall.isCue(key) ? cuePose : .home)
        }
        refreshBoardSelection(snapshot)
    }

    private func refreshBoardSelection(_ snapshot: BoardSnapshot, settlingBreak: Bool = false) {
        let keepCameraContext = settlingBreak && scene.cameraRig?.p01AnchoredTransitions == true
        refreshOnTableKeys()
        if let t = selectedTargetKey, snapshot.onTable[t] == nil { selectedTargetKey = nil }
        if selectedTargetKey == nil { autoSelectTarget(keepingCameraContext: keepCameraContext) }
        // Settled P01 free aim recommends a ball with no pocket, just like an ordinary shot.
        if selectedTargetKey != nil, selectedPocketIndex < 0,
           !keepCameraContext || preferredAimMode == .pocket { selectBestPocket() }
        if keepCameraContext { frameP01AutomaticSelection() }
        recompute()
    }

    func renameSequence(_ name: String) {
        sequence.name = name.isEmpty ? "未命名走位" : name
        sequence.updatedAt = Date()
    }

    // MARK: - Sequence tryout mode（Q19.2④：动作库试打「序列」模式）

    /// 试打序列模式：按 drill 出片序列 `steps` 逐杆演示（隐藏瞄准轮，打点/力度只读展示本杆真值，
    /// 主键三态走完整序列，杆间停顿）。复用既有单杆回放骨架
    /// （`SequenceReplayResolver.solve` + `scene.runCueStroke` + `TrajectoryPlayback`），不另造播放器。

    // Guided playback owns its clock; board changes and camera travel finish before aiming.
    enum GuidedSequencePhase { case idle, arranging, transitioning, aiming, moving, holding, finished }
    @Published private(set) var guidedSequencePhase: GuidedSequencePhase = .idle
    private var guidedShotView: SequenceSceneTransition.Address?
    private var guidedPendingWork: (() -> Void)?
    private var guidedDeadline: TimeInterval = 0
    private var guidedRemainingDelay: TimeInterval = 0
    private var guidedScheduleRevision = 0

    private func scheduleGuidedSequence(after delay: TimeInterval, _ work: @escaping () -> Void) {
        guidedScheduleRevision += 1
        let revision = guidedScheduleRevision
        let generation = sequencePlaybackGeneration
        guidedPendingWork = work
        guidedDeadline = ProcessInfo.processInfo.systemUptime + delay
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            guard let self, self.sequencePlaybackGeneration == generation,
                  self.guidedScheduleRevision == revision, self.isSequencePlaying else { return }
            self.guidedPendingWork = nil
            work()
        }
    }

    private func performGuidedWhenResumed(_ work: @escaping () -> Void) {
        if isSequencePaused {
            guidedPendingWork = work
            guidedRemainingDelay = 0
        } else if isSequencePlaying { work() }
    }

    private func pauseGuidedSequence() {
        guidedRemainingDelay = max(0, guidedDeadline - ProcessInfo.processInfo.systemUptime)
        guidedScheduleRevision += 1
        scene.isPaused = true
        if cameraMode == .perspective3D { SequenceSceneTransition.freezeCamera(in: scene) }
        cameraTransitionBusy = false
        pauseRequested = false
        sequencePlayState = .paused
    }

    func suspendGuidedSequence() {
        guard isGuidedTryout, isSequenceMode, isSequencePlaying else { return }
        ShotAudioScheduler.shared.cancel()
        pauseGuidedSequence()
    }

    @discardableResult
    func enterGuidedSequenceCamera(animated: Bool) -> Bool {
        guard isGuidedTryout, isSequenceMode, cameraMode == .perspective3D,
              let view = guidedShotView else { return false }
        let accepted = SequenceSceneTransition.enterThirdPerson(in: scene, address: view, animated: animated)
        cameraTransitionBusy = scene.cameraRig?.isTransitioning == true
        return accepted
    }

    func guidedSequenceCameraModeChanged() {
        guard isGuidedTryout, isSequenceMode, isSequencePlaying,
              guidedSequencePhase == .transitioning else { return }
        if cameraMode == .perspective3D { enterGuidedSequenceCamera(animated: true) }
    }

    private func runGuidedSequenceStep(_ i: Int, restoreAuthoredBoard: Bool) {
        scene.cameraRig?.endP01RollingShot()
        sequenceStepIndex = i
        clearTrajectory()
        scene.hideCueStick()
        cancelPendingSelectionCamera()
        if cameraMode == .perspective3D { SequenceSceneTransition.freezeCamera(in: scene) }
        isPlaying = true
        let step = sequenceSteps[i]
        let changesBoard = (restoreAuthoredBoard && SequenceSceneTransition.requiresBoardChange(
            after: currentSnapshot(), before: step.before)) || (i > 0 && SequenceSceneTransition.requiresBoardChange(
            after: sequenceSteps[i - 1].after, before: step.before))
        if changesBoard {
            guidedSequencePhase = .arranging
            let generation = sequencePlaybackGeneration
            SequenceSceneTransition.arrange(step.before, in: scene) { [weak self] in
                guard let self, self.sequencePlaybackGeneration == generation else { return }
                self.performGuidedWhenResumed { [weak self] in
                    guard let self else { return }
                    SequenceSceneTransition.finishArrangement(step.before, in: self.scene)
                    self.refreshOnTableKeys()
                    self.solveGuidedSequenceStep(i)
                }
            }
        } else { solveGuidedSequenceStep(i) }
    }

    private func solveGuidedSequenceStep(_ i: Int) {
        var step = sequenceSteps[i]
        // Live positions and orientations remain authoritative for continuous shots.
        step.before = currentSnapshot()
        restoreShotParams(step.shot)
        guard step.before.onTable[PositionPlayBall.cueKey] != nil,
              step.shot.isFree || step.before.onTable[step.shot.targetKey] != nil,
              let pred = SequenceReplayResolver.solve(step: sequenceSteps[i], before: step.before, surfaceY: surfaceY),
              pred.feasible, pred.hasFinalTableState, let recorder = pred.recorder, pred.duration > 0.05,
              let cue = scene.cueBallNode, !cue.isHidden else {
            solvedShot = nil
            clearTrajectory(); scene.hideCueStick()
            isPlaying = false
            sequencePlayState = .paused
            pauseRequested = false
            sequenceStepUnavailable = true
            guidedSequencePhase = .idle
            statusText = sequenceStatusText(i) + " · 当前球位无法接续，请选择其他杆"
            return
        }
        let completed = SolvedShot(before: step.before, shot: step.shot, prediction: pred)
        solvedShot = completed
        guidedShotView = .init(cue: cue.position, aim: pred.cueStrikeDirection, shot: step.shot)
        guidedSequencePhase = .transitioning
        enterGuidedSequenceCamera(animated: true)
        waitForGuidedCamera { [weak self] in
            guard let self else { return }
            self.guidedSequencePhase = .aiming
            self.applySolvedShot(completed)
            self.statusText = self.sequenceStatusText(i)
            let aim = pred.cueStrikeDirection
            let strike = CueStroke.strikePosition(cue: cue.position, aim: aim,
                                                 spinX: step.shot.spinX, spinY: step.shot.spinY)
            self.lastAimDirection = aim
            self.scene.updateCueStick(cueBallPosition: strike, aimDirection: aim)
            let clearance = TrajectoryPlayback(recorder: recorder,
                                               surfaceY: self.surfaceY + AngleSceneCalculator.ballRadius)
            let generation = self.sequencePlaybackGeneration
            self.scheduleGuidedSequence(after: 0.45) { [weak self] in
                guard let self else { return }
                #if DEBUG
                self.sequenceShotEventsObserver?(step.id, pred.events)
                #endif
                self.scene.runCueStroke(strikePosition: strike, aim: aim, velocity: Float(step.shot.velocity),
                    clearanceProbe: { clearance.allBallCentersByName(at: Float($0)) }) { [weak self] in
                    guard let self, self.sequencePlaybackGeneration == generation else { return }
                    self.performGuidedWhenResumed { [weak self] in
                        guard let self else { return }
                        self.scene.cameraRig?.beginP01RollingShot(cue: cue.position, aim: aim)
                        self.guidedSequencePhase = .moving
                        self.runSequencePlayback(step: step, prediction: pred, recorder: recorder, index: i)
                    }
                }
            }
        }
    }

    private func waitForGuidedCamera(_ completion: @escaping () -> Void) {
        guard isSequencePlaying else { return }
        if cameraMode == .perspective3D, scene.cameraRig?.isTransitioning == true {
            scheduleGuidedSequence(after: 1.0 / 60) { [weak self] in self?.waitForGuidedCamera(completion) }
        } else { cameraTransitionBusy = false; completion() }
    }

    /// Shot pauses settle at the boundary; guided board/camera phases can pause immediately.
    enum SequencePlayState { case idle, playing, paused }

    /// 序列模式激活标志（进袋/自由/序列三选一里的「序列」）。
    @Published private(set) var isSequenceMode = false
    /// 播放态（idle / playing / paused）。
    @Published private(set) var sequencePlayState: SequencePlayState = .idle
    /// 当前正在逐杆演示。
    var isSequencePlaying: Bool { sequencePlayState == .playing }
    /// Paused at the shot result, or within a guided board/camera phase.
    var isSequencePaused: Bool { sequencePlayState == .paused }
    /// 当前呈现/播放的杆序（0-based）。
    @Published private(set) var sequenceStepIndex = 0
    /// 演示是否已走完整条序列。
    @Published private(set) var sequenceFinished = false
    /// 已按下暂停、正等当前杆打完（按钮置灰示意"已收到"）。
    var isSequencePausePending: Bool { sequencePlayState == .playing && pauseRequested }
    /// 暂停态下可「上一杆」（重播前一杆后仍停在暂停态）。
    var canReplayPreviousStep: Bool { isSequencePaused && completedStepIndex > 0 }
    /// 暂停态下可「重播」刚播完的这一杆。
    var canReplayCurrentStep: Bool { isSequencePaused && completedStepIndex >= 0 }

    private var sequenceSteps: [SequenceStep] = []
    /// 杆间停顿（秒）。
    private static let sequenceInterShotPause: TimeInterval = 0.7
    /// 整条序列播完后停在终局的观察时长，之后自动回初始球形（v28 Q5）。
    private static let sequenceFinishHold: TimeInterval = 1.2
    /// Only drill tryout owns manual step navigation and holds the final board.
    var isGuidedTryout = false
    private var sequencePlaybackGeneration = UUID()
    private var sequenceStepUnavailable = false
    /// 「打完当前杆后停」请求位。**只在杆间边界消费**——按下暂停就翻 `sequencePlayState`
    /// 会被 `runSequenceStep` 的存活 guard 判成已停，把飞行中的这一杆掐断在半空。
    @Published private(set) var pauseRequested = false
    /// 已播完并落定的杆序；-1 = 本轮尚未播过任何一杆。
    private var completedStepIndex = -1
    /// 逐杆解缓存（懒填）：同一杆重播/回退时不再重复求解。
    private var sequenceRailsBefore: [Int: PocketRailSnapshot] = [:]
    private var sequencePredictionCache: [Int: ShotPrediction] = [:]
    /// 批量出片台「播放序列」：播完后恢复的编辑盘面与击打参数（非 nil = 预览中）。
    private var recordedSequencePreviewRestore: RecordedSequencePreviewRestore?

    /// 录制序列预览收尾态（盘面 + 击打参数；不改 `sequence.steps`）。
    private struct RecordedSequencePreviewRestore {
        let selection: AimSelectionSnapshot
        let rails: PocketRailSnapshot
        let board: BoardSnapshot
        let aimMode: AimMode
        let velocity: Double
        let spinX: Double
        let spinY: Double
        let selectedTargetKey: String?
        let selectedPocketIndex: Int
        let freeAimDir: SCNVector3?
    }

    /// 该 drill 是否具备可逐杆播放的序列（≥1 杆）。
    var hasSequence: Bool { !sequenceSteps.isEmpty }

    /// 批量出片台：预览播放内存录制序列（≥1 杆）。播完自动恢复编辑盘面与参数，不改录制内容。
    func previewPlayRecordedSequence() {
        guard !isPlaying, !isSequencePlaying, !isSequenceMode, !isViewingAuthoringInitial,
              !sequence.steps.isEmpty else { return }
        recordedSequencePreviewRestore = RecordedSequencePreviewRestore(
            selection: selectionSnapshot,
            rails: scene.railInventory.snapshot(),
            board: currentSnapshot(),
            aimMode: aimMode,
            velocity: velocity,
            spinX: spinX,
            spinY: spinY,
            selectedTargetKey: selectedTargetKey,
            selectedPocketIndex: selectedPocketIndex,
            freeAimDir: freeAimDir
        )
        invalidatePendingPredict()
        configureSequence(sequence.steps)
        isSequenceMode = true
        sequencePlayState = .playing
        pauseRequested = false
        completedStepIndex = -1
        sequenceFinished = false
        sequenceStepIndex = 0
        statusText = "序列预览 · 第 1/\(sequence.steps.count) 杆"
        runSequenceStep(0)
    }

    /// 注入试打序列（View onAppear 调用一次）。
    func configureSequence(_ steps: [SequenceStep]) {
        sequenceSteps = steps
        sequencePredictionCache = [:]
        sequenceRailsBefore = [0: PocketRailSnapshot()]
    }

    var canContinueTryoutSequence: Bool { !sequenceStepUnavailable }

    var canGoToPreviousTryoutStep: Bool {
        isGuidedTryout && hasSequence && !isPlaying && !isSequencePlaying && sequenceStepIndex > 0
    }
    var canGoToNextTryoutStep: Bool {
        isGuidedTryout && hasSequence && !isPlaying && !isSequencePlaying && sequenceStepIndex + 1 < sequenceSteps.count
    }
    func tryoutStatusText(orientation: PocketDisplay.Orientation) -> String {
        let selection = aimSelectionLabel(orientation: orientation)
        return hasSequence ? "第 \(sequenceStepIndex + 1)/\(sequenceSteps.count) 杆 · \(selection)" : selection
    }

    private func resetTryoutCameraContext() {
        guard isGuidedTryout else { return }
        if temporaryTopDownActive { cancelTemporaryTopDown() }
        cancelPendingSelectionCamera()
        p01TargetCameraSelection = nil
        cameraTransitionBusy = false
        scene.discardSavedPerspectiveView()
        if scene.cameraRig?.cameraPolicy != .p01Replayable { enablePlayerCameraControls(policy: .p01Replayable) }
    }

    func enterTryoutFreeMode(aimMode: AimMode) {
        guard isGuidedTryout, hasSequence, !isPlaying, !isSequencePlaying else { return }
        exitSequenceMode()
        resetTryoutCameraContext()
        resetSequenceProgress()
        prepareTryoutStep(0, aimMode: aimMode)
        if cameraMode == .perspective3D {
            requestPlayerView(.thirdPerson, animated: false, resetThirdPerson: true)
        }
    }

    func moveTryoutStep(by offset: Int) {
        guard isGuidedTryout, !isPlaying, !isSequencePlaying else { return }
        let next = sequenceStepIndex + offset
        guard sequenceSteps.indices.contains(next) else { return }
        if isSequenceMode { playSingleSequenceStep(next) }
        else { prepareTryoutStep(next, aimMode: preferredAimMode) }
    }

    private func prepareTryoutStep(_ index: Int, aimMode preference: AimMode) {
        let step = sequenceSteps[index]
        sequenceStepIndex = index
        loadBoard(step.before)
        restoreShotParams(step.shot)
        // Preserve the user's aim assistance choice, but load this step's target,
        // pocket and reference power/spin instead of recommending a marker ball.
        preferredAimMode = preference
        temporaryFreeReason = nil
        if preference == .free, !step.shot.isFree {
            lastAimDirection = nil
            freeAimDir = defaultFreeAim()
        }
        aimMode = preference
        applyBoard(step.before, cuePose: .reseat)
    }

    /// 取第 i 杆的可行解（命中缓存即返回；未命中同步求解并回填）。
    /// 只做懒缓存、不做后台预解：求解链路未验证可重入，与主线程求解并发会打崩 App
    /// （实测：整条序列后台预解 + 播放期间主线程求解 ⇒ Lost connection）。
    /// Used for static authored previews and export playback; guided continuation solves the live board.
    private func prediction(forStep i: Int) -> ShotPrediction? {
        if let cached = sequencePredictionCache[i] { return cached }
        guard i >= 0, i < sequenceSteps.count else { return nil }
        let step = sequenceSteps[i]
        guard let pred = SequenceReplayResolver.solve(
            step: step, surfaceY: surfaceY
        ), pred.feasible, pred.hasFinalTableState else { return nil }
        sequencePredictionCache[i] = pred
        return pred
    }

    /// 进入序列模式：复位到第 0 杆击打前并预览该杆轨迹。
    func enterSequenceMode() {
        guard hasSequence, !isPlaying, !isSequencePlaying else { return }
        resetTryoutCameraContext()
        invalidatePendingPredict()
        isSequenceMode = true
        resetSequenceProgress()
        presentSequenceStep(0)
    }

    /// 退出序列模式（切到进袋/自由）：硬停 + 清预览态，交由宿主 `loadBoard(initial)` 恢复正常求解。
    func exitSequenceMode() {
        guard isSequenceMode else { return }
        hardStopSequence()
        isSequenceMode = false
        clearTrajectory()
        scene.hideCueStick()
    }

    /// 硬停：掐掉飞行中的球动作与音频，清空全部播放请求位。
    /// 切模式 / 退出页面等「不再演示」的路径走这里；「暂停」**不**走这里。
    private func hardStopSequence() {
        if isGuidedTryout {
            SequenceSceneTransition.cancelArrangement(in: scene)
            for node in scene.allBallNodes.values { node.removeAllActions() }
            scene.isPaused = false
            if cameraMode == .perspective3D { SequenceSceneTransition.freezeCamera(in: scene) }
            cameraTransitionBusy = false
        }
        scene.railInventory.cancelPlayback()
        ShotAudioScheduler.shared.cancel()
        for key in onTableKeys { if let node = scene.allBallNodes[key] { TableBallPulse.restore(node); node.removeAllActions() } }
        isPlaying = false
        resetSequenceProgress()
    }

    private func resetSequenceProgress() {
        scene.isPaused = false
        guidedScheduleRevision += 1
        guidedPendingWork = nil
        guidedShotView = nil
        guidedSequencePhase = .idle
        sequencePlaybackGeneration = UUID()
        sequenceStepUnavailable = false
        sequencePlayState = .idle
        pauseRequested = false
        completedStepIndex = -1
        sequenceFinished = false
        sequenceStepIndex = 0
    }

    /// 「重摆球形」在序列模式下 = 从头重演（复位到第 0 杆）。暂停态下同样可用。
    func restartSequence() {
        guard isSequenceMode, !isPlaying, !isSequencePlaying else { return }
        resetSequenceProgress()
        presentSequenceStep(0)
    }

    /// 呈现第 i 杆击打前局面 + 预览轨迹/瞄准（静态，不播放）。
    private func presentSequenceStep(_ i: Int) {
        guard i >= 0, i < sequenceSteps.count else { return }
        sequenceStepIndex = i
        let step = sequenceSteps[i]
        placeSequenceBoard(step.before)
        if let rails = sequenceRailsBefore[i] { scene.railInventory.restore(rails) }
        else if isGuidedTryout { scene.railInventory.restore(PocketRailSnapshot()) }
        // 恢复该杆参数供假想球/瞄准线绘制（didSet 的 recompute 已被 isSequenceMode 拦截）。
        restoreShotParams(step.shot)
        sequenceStepUnavailable = false
        if let pred = prediction(forStep: i) {
            applySolvedShot(SolvedShot(before: step.before, shot: step.shot, prediction: pred))
            if isGuidedTryout, let cue = scene.cueBallNode {
                guidedShotView = .init(cue: cue.position, aim: pred.cueStrikeDirection, shot: step.shot)
                enterGuidedSequenceCamera(animated: false)
            }
        } else {
            solvedShot = nil
            clearTrajectory()
            scene.hideCueStick()
        }
        statusText = sequenceStatusText(i)
    }

    /// 主击键统一入口：idle → 开播；playing → 请求打完当前杆后暂停；paused → 继续。
    func toggleSequencePlayback() {
        switch sequencePlayState {
        case .idle: playSequence()
        case .playing: requestSequencePause()
        case .paused: resumeSequence()
        }
    }

    /// 从当前呈现杆走完整条序列（逐杆播放、杆间停顿）。
    func playSequence() {
        guard isSequenceMode, hasSequence, !isPlaying, sequencePlayState == .idle else { return }
        // 终局停留期（自动复位还没到）内再点「击打」：先回初始球形，否则
        // `sequenceStepIndex` 还停在最后一杆，会变成「只重播最后一杆」。
        if sequenceFinished {
            resetSequenceProgress()
            presentSequenceStep(0)
        }
        pauseRequested = false
        sequenceFinished = false
        sequencePlayState = .playing
        runSequenceStep(sequenceStepIndex)
    }

    /// 「暂停」：不打断飞行中的这一杆——等它播完落定后停在该杆终局（v28 Q1 语义）。
    func requestSequencePause() {
        guard sequencePlayState == .playing else { return }
        if isGuidedTryout, [.arranging, .transitioning, .holding].contains(guidedSequencePhase) {
            pauseGuidedSequence()
            return
        }
        pauseRequested = true
    }

    /// 「继续」：从暂停处的下一杆接着播到底。
    func resumeSequence() {
        guard sequencePlayState == .paused, !sequenceStepUnavailable else { return }
        if isGuidedTryout, guidedPendingWork != nil || isPlaying {
            scene.isPaused = false
            sequencePlayState = .playing
            if guidedSequencePhase == .transitioning { enterGuidedSequenceCamera(animated: true) }
            if let work = guidedPendingWork { scheduleGuidedSequence(after: guidedRemainingDelay, work) }
            return
        }
        scene.isPaused = false
        let next = completedStepIndex + 1
        guard next < sequenceSteps.count else {
            sequencePlayState = .playing
            finishSequencePlayback()
            return
        }
        pauseRequested = false
        sequencePlayState = .playing
        runSequenceStep(next)
    }

    /// 「上一杆」：重播上一杆，播完仍停在暂停态（仅暂停后可用）。
    func replayPreviousSequenceStep() {
        guard canReplayPreviousStep else { return }
        playSingleSequenceStep(completedStepIndex - 1)
    }

    /// 「重播」：重播刚播完的这一杆，播完仍停在暂停态。
    func replayCurrentSequenceStep() {
        guard canReplayCurrentStep else { return }
        playSingleSequenceStep(completedStepIndex)
    }

    /// 单杆重播：预置暂停请求位 ⇒ 这一杆播完在杆间边界自动停回暂停态。
    private func playSingleSequenceStep(_ i: Int) {
        guard isSequenceMode, !isPlaying, i >= 0, i < sequenceSteps.count else { return }
        sequencePlaybackGeneration = UUID()
        guidedScheduleRevision += 1
        guidedPendingWork = nil
        scene.isPaused = false
        sequenceStepUnavailable = false
        pauseRequested = true
        sequenceFinished = false
        sequencePlayState = .playing
        runSequenceStep(i, restoreAuthoredBoard: true)
    }

    private func runSequenceStep(_ i: Int, restoreAuthoredBoard: Bool = false) {
        guard sequencePlayState == .playing else { return }
        guard i >= 0, i < sequenceSteps.count else {
            finishSequencePlayback()
            return
        }
        if isGuidedTryout {
            runGuidedSequenceStep(i, restoreAuthoredBoard: restoreAuthoredBoard)
            return
        }
        sequenceStepIndex = i
        let step = sequenceSteps[i]
        // Authoring previews honor every stored start, including single-shot edits.
        placeSequenceBoard(step.before)
        if let rails = sequenceRailsBefore[i] { scene.railInventory.restore(rails) }
        else if isGuidedTryout { scene.railInventory.restore(PocketRailSnapshot()) }
        restoreShotParams(step.shot)

        let replayPrediction = prediction(forStep: i)
        guard let pred = replayPrediction, pred.feasible, pred.hasFinalTableState,
              let recorder = pred.recorder, pred.duration > 0.05,
              let cueNode = scene.allBallNodes[PositionPlayBall.cueKey], !cueNode.isHidden else {
            if isGuidedTryout {
                clearTrajectory()
                scene.hideCueStick()
                isPlaying = false
                sequencePlayState = .paused
                pauseRequested = false
                sequenceStepUnavailable = true
                statusText = sequenceStatusText(i) + " · 本杆暂无法演示，请选择其他杆"
                return
            }
            // 本杆不可行：落到录制结果并推进（不阻断整条演示），但明说跳过——
            // 否则用户只看到球凭空瞬移、没有任何解释。
            clearTrajectory()
            scene.hideCueStick()
            statusText = sequenceStatusText(i) + " · 本杆无可行解，已跳过"
            applySequenceRest(step: step, prediction: nil)
            scheduleNextSequenceStep(after: i)
            return
        }

        #if DEBUG
        sequenceShotEventsObserver?(step.id, pred.events)
        #endif
        let aim = pred.cueStrikeDirection
        // C7：预告线 + 杆同现 → 静止瞄准定格 0.3～0.5s → 直接运杆（出杆前不 hide）。
        // 须先写入本杆 solvedShot：`drawTrajectory` 用 `solvedShot.shot.targetKey` 取进球线球色；
        // 不更新会沿用上一杆/编辑态目标键，颜色与当前目标球不一致。
        applySolvedShot(SolvedShot(before: step.before, shot: step.shot, prediction: pred))
        let strikePos = CueStroke.strikePosition(cue: cueNode.position, aim: aim, spinX: step.shot.spinX, spinY: step.shot.spinY)
        lastAimDirection = aim
        scene.updateCueStick(cueBallPosition: strikePos, aimDirection: aim)
        isPlaying = true
        statusText = sequenceStatusText(i)
        let clearancePlayback = TrajectoryPlayback(
            recorder: recorder, surfaceY: surfaceY + AngleSceneCalculator.ballRadius
        )
        let generation = sequencePlaybackGeneration
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard let self, self.sequencePlaybackGeneration == generation, self.isSequencePlaying, self.isPlaying else { return }
            self.scene.runCueStroke(
                strikePosition: strikePos, aim: aim, velocity: Float(step.shot.velocity),
                clearanceProbe: { clearancePlayback.allBallCentersByName(at: Float($0)) }
            ) { [weak self] in
                guard self?.sequencePlaybackGeneration == generation else { return }
                self?.runSequencePlayback(step: step, prediction: pred, recorder: recorder, index: i)
            }
        }
    }

    /// 触球瞬间：收杆、按真实轨迹回放球体（复用 `TrajectoryPlayback` 骨架）。
    private func runSequencePlayback(step: SequenceStep, prediction: ShotPrediction,
                                     recorder: TrajectoryRecorder, index i: Int) {
        let generation = sequencePlaybackGeneration
        // 出杆完成回调是从场景动画里回来的，期间可能已被 `hardStopSequence` 掐断。
        guard sequencePlayState == .playing else { return }
        statusText = sequenceStatusText(i)
        clearTrajectory()
        let yLevel = surfaceY + AngleSceneCalculator.ballRadius
        let playback = scene.shotPlayback(recorder: recorder, surfaceY: yLevel, prediction: prediction)
        let settle = playback.duration   // G15：播到引擎自然静止

        var completionDuration: TimeInterval = 0
        var cueAction: SCNAction?
        for key in onTableKeys {
            guard let node = scene.allBallNodes[key], !node.isHidden else { continue }
            let name = PositionPlayShotSolver.predName(boardKey: key, shot: step.shot)
            let action = playback.action(for: node, ballName: name, speed: 1.0,
                                         removeOnPocket: false, maxSimTime: settle)
            completionDuration = max(completionDuration, action?.duration ?? 0)
            if key == PositionPlayBall.cueKey {
                cueAction = action
            } else if let action {
                node.runAction(action)
            }
        }
        let hasLegacyCapture = prediction.pocketedBalls.contains {
            playback.collectionOpacity(ballName: $0, time: 0) == nil
        }
        if hasLegacyCapture { completionDuration += TrajectoryPlayback.pocketSettleDuration + 0.1 }
        if let cueAction, let cueNode = scene.allBallNodes[PositionPlayBall.cueKey] {
            let finishPlayback: @MainActor @Sendable () -> Void = { [weak self] in
                guard let self, self.sequencePlaybackGeneration == generation else { return }
                let finish = { [weak self] in
                    self?.applySequenceRest(step: step, prediction: prediction)
                    self?.scheduleNextSequenceStep(after: i)
                }
                if self.isGuidedTryout { self.performGuidedWhenResumed(finish) }
                else if self.isSequencePlaying { finish() }
            }
            cueNode.runAction(.group([cueAction, .wait(duration: completionDuration)])) {
                Task { @MainActor in finishPlayback() }
            }
            ShotAudioScheduler.shared.play(prediction: prediction)
        } else {
            applySequenceRest(step: step, prediction: prediction)
            scheduleNextSequenceStep(after: i)
        }
    }

    /// 一杆演示收尾：把球体落到静止位（有预测用引擎终位，否则用录制 after），清动画。
    private func applySequenceRest(step: SequenceStep, prediction: ShotPrediction?) {
        scene.railInventory.finishPlayback()
        ShotAudioScheduler.shared.cancel()
        let yLevel = surfaceY + AngleSceneCalculator.ballRadius
        if let pred = prediction {
            let potted = Set(pred.pocketedBalls.map { boardKey(forPredName: $0, shot: step.shot) })
            for key in onTableKeys {
                guard let node = scene.allBallNodes[key] else { continue }
                if node.parent == nil { scene.rootNode.addChildNode(node) }
                TableBallPulse.restore(node)
                node.removeAllActions()
                node.opacity = 1
                if potted.contains(key) {
                    node.isHidden = true
                } else {
                    node.isHidden = false
                    let predName = PositionPlayShotSolver.predName(boardKey: key, shot: step.shot)
                    if !isGuidedTryout, let p = pred.finalPositions[predName] {
                        node.position = SCNVector3(p.x, yLevel, p.z)
                    }
                }
            }
        } else {
            placeSequenceBoard(step.after)
        }
        refreshOnTableKeys()
        isPlaying = false
        scene.hideCueStick()
        clearTrajectory()
    }

    /// 序列模式摆盘：位置按快照，**姿态沿用球当前朝向**（DR-304）。
    ///
    /// 连续演示里第 i+1 杆的 `before` 就是第 i 杆停稳的局面，`place` 默认 `.home` 会在杆间停顿
    /// 0.7 s 后把刚停稳的贴纸重置成单位姿态/home——这正是动作库试打里「球停住后隔一下原地转」。
    /// 姿态只随物理回放变化；重摆/回到某杆时位置会跳，朝向保持当前值即可，不编默认值。
    /// 进袋后重新上桌的球（当前隐藏、无姿态可考）按 `.home` 摆放。
    private func placeSequenceBoard(_ board: BoardSnapshot) {
        let poses = scene.captureBallPoses()
        scene.hideAllBalls()
        for (key, pt) in board.onTable { place(key: key, normalized: pt) }
        scene.restoreBallPoses(poses)
        refreshOnTableKeys()
    }

    /// 杆间边界：本杆已落定。暂停请求只在这里兑现，保证「停在当前杆结束时的球位」。
    private func scheduleNextSequenceStep(after i: Int) {
        guard sequencePlayState == .playing else { return }
        sequenceRailsBefore[i + 1] = scene.railInventory.snapshot()
        completedStepIndex = i
        if isGuidedTryout { guidedSequencePhase = .holding }
        if isGuidedTryout, i == sequenceSteps.count - 1 {
            finishSequencePlayback()
            return
        }
        if pauseRequested {
            pauseRequested = false
            sequencePlayState = .paused
            sequenceStepIndex = i
            statusText = sequenceStatusText(i)
            return
        }
        let next = i + 1
        guard next < sequenceSteps.count else {
            finishSequencePlayback()
            return
        }
        if isGuidedTryout {
            scheduleGuidedSequence(after: SequenceSceneTransition.resultHold) { [weak self] in
                self?.runSequenceStep(next)
            }
            return
        }
        let generation = sequencePlaybackGeneration
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(Self.sequenceInterShotPause * 1_000_000_000))
            guard self.sequencePlaybackGeneration == generation, self.sequencePlayState == .playing else { return }
            self.runSequenceStep(next)
        }
    }

    private func finishSequencePlayback() {
        if isGuidedTryout { guidedSequencePhase = .finished }
        sequencePlayState = .idle
        pauseRequested = false
        isPlaying = false
        sequenceFinished = true
        scene.hideCueStick()
        if let restore = recordedSequencePreviewRestore {
            recordedSequencePreviewRestore = nil
            let shotCount = sequence.steps.count
            // 须先退出序列模式，否则 applyBoard → recompute 会被挡。
            isSequenceMode = false
            sequenceFinished = false
            clearTrajectory()
            restoreEditingState(restore)
            applyBoard(restore.board, cuePose: .unchanged)
            scene.railInventory.restore(restore.rails)
            updatePocketHighlights()
            statusText = "序列预览完成 · \(shotCount) 杆"
            return
        }
        statusText = "序列演示完成"
        if isGuidedTryout { return }
        // v28 Q5：终局停留片刻供观察，随后自动回到初始球形并预览第 1 杆。
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(Self.sequenceFinishHold * 1_000_000_000))
            // 停留期间用户可能已重摆/切模式/重新开播——任一发生就放弃这次自动复位。
            guard self.isSequenceMode, self.sequencePlayState == .idle,
                  self.sequenceFinished, !self.isPlaying else { return }
            self.resetSequenceProgress()
            self.presentSequenceStep(0)
        }
    }

    /// 预览收尾：写回播放前的瞄准/力度/打点（中间可能多求一次；由随后 `applyBoard` 以正确盘面收口）。
    private func restoreEditingState(_ restore: RecordedSequencePreviewRestore) {
        selectionChangeDepth += 1
        defer { selectionChangeDepth -= 1; restoreSelection(restore.selection) }
        velocity = restore.velocity
        spinX = restore.spinX
        spinY = restore.spinY
        if restore.aimMode == .free {
            freeAimDir = restore.freeAimDir
            aimMode = .free
        } else {
            selectedTargetKey = restore.selectedTargetKey
            selectedPocketIndex = restore.selectedPocketIndex
            aimMode = .pocket
        }
    }

    /// 序列模式副标题：第 n/N 杆 · 打 X 号 · 打点 · 力度。
    /// v28 Q3：不带袋口——顶部只说「打哪颗球、什么杆法、多大力」，袋口由台面高亮自证。
    private func sequenceStatusText(_ i: Int) -> String {
        guard i >= 0, i < sequenceSteps.count else { return "序列演示完成" }
        let step = sequenceSteps[i]
        var parts = ["第 \(i + 1)/\(sequenceSteps.count) 杆"]
        if step.shot.isFree {
            parts.append("自由球")
        } else {
            parts.append("打 \(PositionPlayBall.shortLabel(for: step.shot.targetKey)) 号")
        }
        parts.append(DrillTryoutBrief.spinPhrase(x: step.shot.spinX, y: step.shot.spinY))
        parts.append(DrillTryoutBrief.powerPhrase(step.shot.velocity))
        return parts.joined(separator: " · ")
    }

    // MARK: - Break flow（T-P18-47：内置开球，替代球形生成器页）

    /// 开球模式 runner。非 nil = 开球模式：台面交互与求解全部挂起，
    /// 拖拽路由到 runner（母球限开球区），停稳散局落座为新真相。
    @Published private(set) var breakRunner: BreakFlowRunner? { didSet { updatePocketHighlights() } }
    var isBreakMode: Bool { breakRunner != nil }
    /// 进开球模式前的桌面（取消开球时恢复）。
    private var boardBeforeBreak: BoardSnapshot?
    private var breakChangeForwarder: AnyCancellable?

    /// 进入开球模式：保存当前桌面 → 挂起求解与可视化 → 摆架。
    /// `manualDeliver`（K6 / D-v8-3a）：停稳后不自动落座，由「取消/重开/完成」
    /// 三态决定何时交付击打阶段。默认 true（自由击球 + Composer 统一手动交付）。
    func startBreakFlow(game: RackGame,
                        manualDeliver: Bool = true,
                        seed: UInt64? = nil,
                        onOutcome: ((BreakOutcome) -> Void)? = nil) {
        guard !isPlaying, !isRecording, breakRunner == nil else { return }
        scene.invalidatePerspectiveView()
        invalidatePendingPredict()
        clearTrajectory()
        scene.clearResultNodes(nodes: &selectionNodes)
        scene.hideCueStick()
        boardBeforeBreak = currentSnapshot()
        let runner = BreakFlowRunner(scene: scene, game: game, seed: seed)
        runner.onInventoryChanged = { [weak self] in self?.refreshOnTableKeys() }
        runner.onBeforeShot = { [weak self] in self?.boardMemory.save() }
        runner.showsAimAssist = showsShotAssists
        runner.autoDeliverOnSettle = !manualDeliver
        // 嵌套 ObservableObject 的变化上抛，驱动宿主视图刷新。
        breakChangeForwarder = runner.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
        runner.onSettled = { [weak self] board in
            guard let self else { return }
            self.teardownBreakFlow()
            self.loadBoard(board, alreadyOnTable: true)
            self.statusText = "开球散局已落座 · 可直接编排击打"
        }
        runner.onOutcomeSettled = { [weak self] outcome in
            onOutcome?(outcome)
            // The new rack can keep the same target key while invalidating its old pocket.
            // Re-evaluate only after the host has applied the new break ruling.
            guard let self, self.usesAutomaticPocketFallback else { return }
            self.refreshLegalAimSelection(keepingCameraContext: self.scene.cameraRig?.p01AnchoredTransitions == true)
        }
        breakRunner = runner
        if scene.cameraRig?.p01AnchoredTransitions == true { strokeGeneration = UUID() }
        runner.rackUp()
        if scene.cameraRig?.usesSurfaceCamera == true || scene.cameraRig?.usesP01Camera == true { requestPlayerView(.thirdPerson) }
    }

    /// Settings commit the selected gameplay directly to the table.
    func selectBreakGame(_ game: RackGame) {
        guard !isPlaying, !isComputing, !isRecording, breakRunner?.isBusy != true else { return }
        if let runner = breakRunner {
            runner.selectGame(game)
        } else {
            startBreakFlow(game: game, manualDeliver: false)
        }
    }

    /// 取消开球模式并恢复进场前桌面。
    func cancelBreakFlow() {
        guard let runner = breakRunner else { return }
        runner.cancel()
        let restore = boardBeforeBreak
        teardownBreakFlow()
        if let restore, !restore.onTable.isEmpty {
            loadBoard(restore)
        } else {
            clearTable()
        }
        scene.railInventory.restore(runner.railsBeforeBreak)
    }

    private func teardownBreakFlow() {
        breakRunner = nil
        breakChangeForwarder = nil
        boardBeforeBreak = nil
    }
}

/// One uncancellable prediction in flight, plus one replaceable latest intent.
/// Invalidating a page never pretends its physical computation has finished.
@MainActor
final class LatestPredictionScheduler<Result> {
    #if DEBUG
    var delayForTesting: TimeInterval = 0
    #endif
    private struct Job {
        let epoch: Int
        let revision: Int
        let compute: () -> Result
        let receive: (Result, Bool) -> Void
    }
    private let queue = DispatchQueue(label: "com.qiuji.latest-prediction", qos: .userInitiated)
    private var epoch = 0
    private var revision = 0
    private var pending: Job?
    private(set) var isRunning = false
    var pendingCount: Int { pending == nil ? 0 : 1 }
    private var lastStart = -Double.infinity
    private var scheduled: DispatchWorkItem?

    func submit(compute: @escaping () -> Result, receive: @escaping (Result, Bool) -> Void) {
        revision += 1
        pending = Job(epoch: epoch, revision: revision, compute: compute, receive: receive)
        drain()
    }

    func invalidate() {
        epoch += 1
        pending = nil
        scheduled?.cancel()
        scheduled = nil
    }

    private func drain() {
        guard !isRunning, pending != nil, scheduled == nil else { return }
        let delay = max(0, 1.0 / 15 - (ProcessInfo.processInfo.systemUptime - lastStart))
        if delay > 0 {
            let item = DispatchWorkItem { [weak self] in
                self?.scheduled = nil
                self?.startLatest()
            }
            scheduled = item
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
        } else { startLatest() }
    }

    private func startLatest() {
        guard !isRunning, let job = pending else { return }
        pending = nil
        isRunning = true
        lastStart = ProcessInfo.processInfo.systemUptime
        #if DEBUG
        let testDelay = delayForTesting
        #endif
        queue.async { [weak self] in
            #if DEBUG
            if testDelay > 0 { Thread.sleep(forTimeInterval: testDelay) }
            #endif
            let result = job.compute()
            DispatchQueue.main.async {
                guard let self else { return }
                self.isRunning = false
                if self.epoch == job.epoch { job.receive(result, self.revision == job.revision) }
                self.drain()
            }
        }
    }
}

// MARK: - Solve trigger debounce (G14)

/// 求解触发去抖调度（问题集合 v5 · G14）：把「何时真正发起求解」与求解本身解耦，便于单测时序而
/// 不触真实求解。
/// - **交互态**（拖瞄准线 / 拖球 / 刻度轮微调）：每次输入都取消上一次待跑并按 `idleInterval` 重排，
///   故拖动过程中持续输入 ⇒ 永不触发；停止输入（无新调用）满 `idleInterval` 后才触发一次。
/// - **离散态**（点选目标/袋口、参数微调）：按 `fastInterval` 触发（保留原 ~20ms 手感）。
@MainActor
final class SolveDebounceScheduler {
    /// G14 规范：拖动/连续调节停止后，停 0.5s（无新输入）才触发求解。
    nonisolated static let defaultIdleInterval: TimeInterval = 0.5
    /// 离散变更的快速去抖（原 `recompute` 20ms）。
    nonisolated static let defaultFastInterval: TimeInterval = 0.02

    var idleInterval: TimeInterval
    var fastInterval: TimeInterval

    /// 延时执行注入点（默认主队列 asyncAfter）；单测替换为可控实现，断言时序而不等待真实时间。
    var scheduleAfter: (TimeInterval, DispatchWorkItem) -> Void = { delay, work in
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private(set) var pending: DispatchWorkItem?
    /// 最近一次排程使用的延时（单测断言：交互态 == idleInterval、离散态 == fastInterval）。
    private(set) var lastScheduledDelay: TimeInterval?

    init(idleInterval: TimeInterval = SolveDebounceScheduler.defaultIdleInterval,
         fastInterval: TimeInterval = SolveDebounceScheduler.defaultFastInterval) {
        self.idleInterval = idleInterval
        self.fastInterval = fastInterval
    }

    /// 排一次求解触发；重复调用取消上一次待跑（拖动中每帧调用 ⇒ 只留最后一次）。
    func schedule(interactive: Bool, delayOverride: TimeInterval? = nil, _ fire: @escaping () -> Void) {
        pending?.cancel()
        let work = DispatchWorkItem(block: fire)
        pending = work
        let delay = delayOverride ?? (interactive ? idleInterval : fastInterval)
        lastScheduledDelay = delay
        scheduleAfter(delay, work)
    }

    func cancel() {
        pending?.cancel()
        pending = nil
        lastScheduledDelay = nil
    }

    /// 是否有未取消的待跑求解（单测辅助）。
    var hasPending: Bool { pending.map { !$0.isCancelled } ?? false }
}


/// Shared view switching for the two shot-page pilots. Never edits shot or break intent.
@MainActor
enum ShotPlayCamera {
    /// A table tap requests a view, never a shot or target selection.
    static func inspectBall(_ key: String, on vm: PositionPlayViewModel) {
        guard vm.cameraMode == .perspective3D, !vm.isPlaying,
              vm.breakRunner == nil, !vm.cuePocketed,
              let cue = vm.scene.cueBallNode, !cue.isHidden,
              vm.onTableKeys.contains(key),
              let target = vm.scene.allBallNodes[key], !target.isHidden else { return }
        if PositionPlayBall.isCue(key) {
            focus(on: vm, entryZoom: 0.25)
            return
        }
        let direction = SCNVector3(target.position.x - cue.position.x, 0,
                                   target.position.z - cue.position.z)
        guard direction.x * direction.x + direction.z * direction.z > 0.0001 else { return }
        vm.scene.discardSavedPerspectiveView()
        vm.scene.cameraRig?.enterAiming(cueBallPosition: cue.position, targetDirection: direction)
    }

    @discardableResult
    static func setMode(_ mode: AngleTrainingScene.CameraMode, on vm: PositionPlayViewModel) -> Bool {
        vm.setAimTableDragging(false)
        vm.setAimWheelDragging(false)
        let needsInitialFocus = mode == .perspective3D && !vm.scene.hasPerspectiveView
        let initializesSurface = needsInitialFocus && (vm.scene.cameraRig?.usesSurfaceCamera == true || vm.scene.cameraRig?.usesP01Camera == true)
        let needsBreakOverview = needsInitialFocus && vm.breakRunner.map { $0.phase != .racked } == true
        if needsInitialFocus && !needsBreakOverview && !initializesSurface {
            focus(on: vm)
            vm.scene.cameraRig?.update(deltaTime: 1)
        }
        vm.cameraMode = mode
        var initialized = false
        vm.scene.setCameraMode(mode, animated: false, initializePerspective: {
            guard initializesSurface else { return false }
            initialized = vm.enterGuidedSequenceCamera(animated: false)
                || vm.requestPlayerView(.thirdPerson, animated: false)
                || vm.scene.cameraRig?.thirdPersonEntryAwaitsLayout == true
            return initialized
        })
        if needsBreakOverview && !initialized {
            observeWholeTable(on: vm)
            vm.scene.cameraRig?.update(deltaTime: 1)
        }
        vm.guidedSequenceCameraModeChanged()
        return initialized
    }

    static func observeBall(_ key: String, on vm: PositionPlayViewModel) {
        guard vm.cameraMode == .perspective3D,
              let node = vm.scene.allBallNodes[key], !node.isHidden else { return }
        vm.scene.discardSavedPerspectiveView()
        vm.scene.cameraRig?.observe(at: vm.scene.visualCenter(of: node))
    }

    static func observePocket(_ index: Int, on vm: PositionPlayViewModel) {
        guard vm.cameraMode == .perspective3D else { return }
        let pockets = AngleSceneCalculator.pocketPositions(surfaceY: vm.scene.surfaceY)
        guard pockets.indices.contains(index) else { return }
        vm.scene.discardSavedPerspectiveView()
        vm.scene.cameraRig?.observe(at: pockets[index])
    }

    static func observeWholeTable(on vm: PositionPlayViewModel) {
        guard vm.cameraMode == .perspective3D,
              vm.scene.cameraRig?.observeWholeTable() == true else { return }
        vm.scene.discardSavedPerspectiveView()
    }

    static func canFocus(on vm: PositionPlayViewModel) -> Bool {
        guard !vm.isPlaying, let cue = vm.scene.cueBallNode, !cue.isHidden else { return false }
        if let runner = vm.breakRunner { return runner.phase == .racked && runner.aimDir != nil }
        return !vm.cuePocketed && (vm.aimMode == .free ? vm.freeAimDir != nil : vm.solvedShot != nil)
    }

    static func focus(on vm: PositionPlayViewModel, entryZoom: Float = 0.5) {
        guard canFocus(on: vm), let cue = vm.scene.cueBallNode else { return }
        let direction = vm.breakRunner?.aimDir
            ?? (vm.aimMode == .free ? vm.freeAimDir : vm.solvedShot?.prediction.cueStrikeDirection)
        guard let direction else { return }
        vm.scene.discardSavedPerspectiveView()
        vm.scene.cameraRig?.enterAiming(cueBallPosition: cue.position, targetDirection: direction, entryZoom: entryZoom)
    }
}

/// Placement along the long string: nearest free position toward the foot rail first,
/// then toward the head rail if that segment is occupied. Avoid quantized 5mm gaps.
enum DailyRespotPlacement {
    static func closestFreeX(foot: Float, lower: Float, upper: Float,
                            radius: Float, occupied: [SCNVector3]) -> Float? {
        let diameter = 2 * radius
        let intervals = occupied.compactMap { point -> ClosedRange<Float>? in
            guard abs(point.z) < diameter else { return nil }
            let dx = sqrt(diameter * diameter - point.z * point.z)
            return (point.x - dx)...(point.x + dx)
        }
        for direction in [Float(-1), Float(1)] {
            var x = foot
            for _ in 0...intervals.count {
                guard x >= lower, x <= upper else { break }
                guard let blocked = intervals.first(where: { $0.contains(x) }) else { return x }
                x = (direction < 0 ? blocked.lowerBound : blocked.upperBound) + direction * 0.00001
            }
        }
        return nil
    }
}

// MARK: - Sequence presentation. Never feed localized copy into archived steps or solver inputs.
extension PositionPlayViewModel {
    func aimSelectionLabel(orientation: PocketDisplay.Orientation, language: CueLanguage) -> String {
        guard language != .simplified else { return aimSelectionLabel(orientation: orientation) }
        guard aimMode == .pocket else { return language.text(.tableFreeMode) }
        guard let target = selectedTargetKey, selectedPocketIndex >= 0 else {
            let prompt: CueLanguage.Key = selectedTargetKey == nil ? .multiTarget : .multiPocket
            return language.text(.tablePocketMode) + " · " + language.text(prompt)
        }
        let pocket = PocketDisplay.name(index: selectedPocketIndex, orientation: orientation, language: language)
        return language.text(.sequenceAim)
            .replacingOccurrences(of: "{number}", with: PositionPlayBall.shortLabel(for: target))
            .replacingOccurrences(of: "{pocket}", with: pocket)
    }

    func tryoutStatusText(orientation: PocketDisplay.Orientation, language: CueLanguage) -> String {
        guard language != .simplified else { return tryoutStatusText(orientation: orientation) }
        let selection = aimSelectionLabel(orientation: orientation, language: language)
        guard hasSequence else { return selection }
        return language.progress(.shotProgress, index: sequenceStepIndex + 1, count: sequenceSteps.count)
            + " · " + selection
    }

    func authoringLandingHint(in language: CueLanguage) -> String? {
        guard let reference = authoringLandingReference, reference.cuePocketed || reference.point == nil else { return nil }
        return language.countText(reference.cuePocketed ? .sequenceCueScratch : .sequenceCueMissing, reference.index + 1)
    }

    func authoringTemplateHint(in language: CueLanguage) -> String? {
        guard let index = authoringTemplateStepIndex, let template = followingShotTemplate else { return nil }
        if aimMode == .pocket, selectedTargetKey == nil {
            return language.countText(.sequenceMissingTarget, index + 1)
        }
        return language.progress(.sequenceImported, index: index + 1, count: template.steps.count)
    }

    func sequenceStatus(in language: CueLanguage) -> String {
        guard language != .simplified else { return statusText }
        // A guided arrangement can advance the index while the previous caption is still on screen.
        // Validate the whole original caption against the exact displayed step, never a user title or note.
        if statusText.hasPrefix("第 "),
           let ordinal = Int(statusText.dropFirst(2).prefix(while: \.isNumber)),
           ordinal > 0, sequenceSteps.indices.contains(ordinal - 1) {
            let base = sequenceStatusText(ordinal - 1)
            let suffix: CueLanguage.Key?
            switch statusText {
            case base: suffix = nil
            case base + " · 当前球位无法接续，请选择其他杆": suffix = .sequenceCannotContinue
            case base + " · 本杆暂无法演示，请选择其他杆": suffix = .sequenceUnavailable
            case base + " · 本杆无可行解，已跳过": suffix = .sequenceSkipped
            default: return statusText
            }
            let shot = sequenceSteps[ordinal - 1].shot
            let target = shot.isFree ? language.text(.tableFreeMode)
                : language.text(.sequenceTarget).replacingOccurrences(of: "{number}", with: PositionPlayBall.shortLabel(for: shot.targetKey))
            var parts = [
                language.progress(.shotProgress, index: ordinal, count: sequenceSteps.count),
                target,
                DrillTryoutBrief.spinPhrase(x: shot.spinX, y: shot.spinY, language: language),
                DrillTryoutBrief.powerPhrase(shot.velocity, language: language)
            ]
            if let suffix { parts.append(language.text(suffix)) }
            return parts.joined(separator: " · ")
        }
        switch statusText {
        case "序列演示完成": return language.text(.sequenceFinished)
        case "序列预览 · 第 1/\(sequence.steps.count) 杆":
            return language.text(.sequencePreview) + " · " + language.progress(.shotProgress, index: 1, count: sequence.steps.count)
        case "序列预览完成 · \(sequence.steps.count) 杆":
            let count = sequence.steps.count
            return language.text(.sequencePreviewDone) + " · " + language.countText(count == 1 ? .libraryShotOne : .libraryShotMany, count)
        case "回放上一杆…": return language.text(.sequenceReplaying)
        case "击球中…": return language.text(.sequenceShooting)
        case "开球散局已落座 · 可直接编排击打": return language.text(.sequenceRackReady)
        case "自由球轨迹已就绪": return language.text(.sequenceFreeReady)
        case "传球路线 · 轨迹已就绪": return language.text(.sequenceComboReady)
        case "进袋 · 母球走位已就绪": return language.text(.sequencePositionReady)
        case "未进袋（试试加大力度或换角度更小的袋口）": return language.text(.sequenceMiss)
        case "从下方球库摆球，点选目标球与袋口": return language.text(.snakeSetup)
        case "请先把母球摆上桌": return language.text(.snakePlaceCue)
        default: break
        }
        if let cap = maxTargetBalls, statusText == "本页最多摆 \(cap) 颗目标球" {
            return language.countText(.sequenceLimit, cap)
        }
        if statusText.hasPrefix("未进袋 · ") {
            for number in 1...15 where statusText == "未进袋 · \(number) 号球挡住线路（已如实模拟）" {
                return language.text(.sequenceBlocked).replacingOccurrences(of: "{number}", with: String(number))
            }
        }
        if statusText.hasPrefix("自由球 · "), let solvedShot, solvedShot.shot.isFree {
            let balls = solvedShot.prediction.pocketedBalls.filter { $0 != ShotInput.cueBallName }
                .map { PositionPlayBall.shortLabel(for: $0) }
            if statusText == "自由球 · \(balls.joined(separator: "、")) 号进袋" {
                return language.text(.sequencePotted)
                    .replacingOccurrences(of: "{balls}", with: balls.joined(separator: language == .english ? ", " : "、"))
            }
        }
        return language.freeTableNotice(statusText)
    }
}
